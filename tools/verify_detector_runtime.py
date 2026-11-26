"""Exercise a temporary synthetic checkpoint in the pinned Linux CPU runtime."""

import hashlib
import importlib.metadata
import json
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import cv2
import numpy as np
import qrcode
import torch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "backend"))

from app.core.species import Species, load_species_configs
from app.services.detection import DetectionUnavailable, FramingError, NoseDetector
from app.services.muzzle_model import ARCHITECTURE, FORMAT_VERSION, build_model, load_checkpoint


def main():
    distributions = {row.metadata["Name"].lower() for row in importlib.metadata.distributions()}
    assert not any(name.startswith("ultralytics") for name in distributions)
    assert "opencv-python-headless" in distributions and "opencv-python" not in distributions
    scan = "https://fixture.invalid/verify/synthetic"
    assert cv2.QRCodeDetector().detectAndDecode(np.asarray(qrcode.make(scan).convert("L")))[0] == scan
    torch.manual_seed(3)
    torch.set_num_threads(2)
    config = load_species_configs(Path("/srv/species_configs"))[Species.cattle]
    image = np.random.default_rng(3).integers(0, 256, (480, 640, 3), dtype=np.uint8)
    with TemporaryDirectory() as folder:
        root = Path(folder)
        detector = NoseDetector(root)
        assert detector.detect(image, config) is None
        checkpoint = detector.checkpoint(config)
        checkpoint.parent.mkdir(parents=True)
        model = build_model(2, config.model.image_size)
        torch.save(
            {
                "format_version": FORMAT_VERSION,
                "architecture": ARCHITECTURE,
                "classes": ["__background__", "muzzle"],
                "state_dict": model.state_dict(),
            },
            checkpoint,
        )
        content = checkpoint.read_bytes()
        output = load_checkpoint(content).predict(image, config.model.image_size)
        assert output["boxes"].shape == (len(output["scores"]), 4)
        assert np.isfinite(output["scores"]).all()
        try:
            result = detector.detect(image, config)
            assert result.metadata["checkpoint_sha256"] == hashlib.sha256(content).hexdigest()
            outcome = "synthetic_box"
        except FramingError as exc:
            outcome = str(exc)
        checkpoint.write_bytes(b"invalid synthetic checkpoint")
        try:
            detector.detect(image, config)
        except DetectionUnavailable:
            pass
        else:
            raise AssertionError("Corrupt checkpoint accepted")
    print(
        json.dumps(
            {
                "synthetic_only": True,
                "runtime": str(torch.__version__),
                "opencv": cv2.__version__,
                "checkpoint_sha256": hashlib.sha256(content).hexdigest(),
                "outcome": outcome,
                "missing_pending": True,
                "corrupt_rejected": True,
                "qr_decoded": True,
            }
        )
    )


if __name__ == "__main__":
    main()
