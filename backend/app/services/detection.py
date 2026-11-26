"""Species-configured permissive torchvision inference; no implicit downloads."""

import hashlib
import stat
from dataclasses import dataclass
from pathlib import Path
from threading import Lock

import numpy as np

from app.core.species import CropConfig, SpeciesConfig
from app.services.muzzle_model import ARCHITECTURE, load_checkpoint


class DetectionUnavailable(Exception):
    pass


class FramingError(Exception):
    pass


@dataclass
class DetectionResult:
    crop: np.ndarray
    metadata: dict


def crop_box(image: np.ndarray, box: list[float], config: CropConfig) -> tuple[np.ndarray, list[int]]:
    height, width = image.shape[:2]
    x1, y1, x2, y2 = box
    if not all(np.isfinite(box)) or x2 <= x1 or y2 <= y1:
        raise FramingError("invalid_box")
    bw, bh = x2 - x1, y2 - y1
    if bw < config.min_width or bh < config.min_height or bw * bh / (width * height) < config.min_area_ratio:
        raise FramingError("muzzle_too_small")
    margin = config.edge_margin_ratio
    if x1 < width * margin or y1 < height * margin or x2 > width * (1 - margin) or y2 > height * (1 - margin):
        raise FramingError("muzzle_cut_off")
    pad = config.padding_ratio
    bounds = [
        max(0, int(x1 - bw * pad)),
        max(0, int(y1 - bh * pad)),
        min(width, int(np.ceil(x2 + bw * pad))),
        min(height, int(np.ceil(y2 + bh * pad))),
    ]
    left, top, right, bottom = bounds
    return image[top:bottom, left:right].copy(), bounds


class NoseDetector:
    def __init__(self, model_root: Path):
        self.model_root = model_root.resolve()
        self._models: dict = {}
        self._lock = Lock()

    def checkpoint(self, config: SpeciesConfig) -> Path:
        path = (self.model_root / config.model.checkpoint).resolve()
        if not path.is_relative_to(self.model_root):
            raise ValueError("Model checkpoint must be within model_root")
        return path

    @staticmethod
    def _fingerprint(path: Path) -> tuple:
        info = path.stat()
        if not stat.S_ISREG(info.st_mode):
            raise DetectionUnavailable("Checkpoint path is not a regular file")
        return (str(path), info.st_mtime_ns, info.st_ctime_ns, info.st_size, info.st_ino)

    def _load(self, path: Path, key: tuple):
        # Deserialize exactly the bytes whose digest is retained, not a second file read.
        content = path.read_bytes()
        digest = hashlib.sha256(content).hexdigest()
        model = load_checkpoint(content)
        if self._fingerprint(path) != key or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise DetectionUnavailable("Checkpoint changed while loading; retry after installation completes")
        # Replacing weights must not retain every historical model in process memory.
        self._models = {old_key: value for old_key, value in self._models.items() if old_key[0] != str(path)}
        self._models[key] = (model, digest)
        return model, digest

    def detect(self, image: np.ndarray, config: SpeciesConfig) -> DetectionResult | None:
        # Transform size and cached modules are shared; serialize model access.
        with self._lock:
            try:
                path = self.checkpoint(config)
                try:
                    key = self._fingerprint(path)
                except FileNotFoundError:
                    return None
                if key not in self._models:
                    self._load(path, key)
                model, digest = self._models[key]
                matches = [i for i, name in model.names.items() if i > 0 and name == config.model.class_name]
                if len(matches) != 1:
                    raise DetectionUnavailable("Checkpoint must contain the configured muzzle class")
                result = model.predict(image, config.model.image_size, config.model.confidence)
                boxes = np.asarray(result["boxes"], dtype=float)
                scores = np.asarray(result["scores"], dtype=np.float32)
                labels = np.asarray(result["labels"])
                count = len(scores)
                if (
                    boxes.shape != (count, 4)
                    or scores.shape != (count,)
                    or labels.shape != (count,)
                    or not np.isfinite(boxes).all()
                    or not np.isfinite(scores).all()
                    or (scores < 0).any()
                    or (scores > 1).any()
                    or not np.issubdtype(labels.dtype, np.integer)
                    or any(label not in model.names for label in labels)
                ):
                    raise DetectionUnavailable("Invalid detector output")
                selected = np.flatnonzero((labels == matches[0]) & (scores >= config.model.confidence))
            except DetectionUnavailable:
                raise
            except Exception as exc:
                raise DetectionUnavailable("Checkpoint could not be loaded or used") from exc
            if len(selected) == 0:
                raise FramingError("no_muzzle_detected")
            if len(selected) != 1:
                raise FramingError("multiple_muzzles_detected")
            box = boxes[selected[0]].tolist()
            confidence = float(scores[selected[0]])
            crop, bounds = crop_box(image, box, config.crop)
            return DetectionResult(
                crop=crop,
                metadata={
                    "species": config.species.value,
                    "box_xyxy": box,
                    "crop_xyxy": bounds,
                    "confidence": confidence,
                    "class_name": config.model.class_name,
                    "checkpoint": config.model.checkpoint,
                    "checkpoint_sha256": digest,
                    "architecture": ARCHITECTURE,
                    "image_size": config.model.image_size,
                    "checkpoint_size_bytes": key[3],
                    "checkpoint_fingerprint": hashlib.sha256(repr(key[1:]).encode("ascii")).hexdigest(),
                },
            )
