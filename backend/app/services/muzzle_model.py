"""Versioned torchvision state dictionaries, with no implicit pretrained downloads."""

import io

import numpy as np

ARCHITECTURE = "fasterrcnn_mobilenet_v3_large_320_fpn"
FORMAT_VERSION = 1


def build_model(num_classes: int, image_size: int):
    from torchvision.models.detection import fasterrcnn_mobilenet_v3_large_320_fpn

    # weights_backbone has a pretrained default upstream: explicitly disable BOTH.
    return fasterrcnn_mobilenet_v3_large_320_fpn(
        weights=None,
        weights_backbone=None,
        num_classes=num_classes,
        min_size=image_size,
        max_size=image_size,
    )


class MuzzleRuntime:
    def __init__(self, model, classes):
        self.model = model.eval()
        self.names = dict(enumerate(classes))

    def predict(self, image: np.ndarray, image_size: int, confidence: float = 0.0) -> dict:
        import torch

        self.model.transform.min_size = (image_size,)
        self.model.transform.max_size = image_size
        # Torchvision discards scores <= its threshold before returning them.
        # Keep the configured boundary and let the wrapper apply its >= rule.
        self.model.roi_heads.score_thresh = float(np.nextafter(np.float32(confidence), np.float32(-np.inf)))
        rgb = np.ascontiguousarray(image[:, :, ::-1].transpose(2, 0, 1))
        tensor = torch.from_numpy(rgb).to(dtype=torch.float32).div(255)
        with torch.inference_mode():
            result = self.model([tensor])[0]
        return {key: result[key].detach().cpu().numpy() for key in ("boxes", "labels", "scores")}


def load_checkpoint(content: bytes) -> MuzzleRuntime:
    import torch

    # Never deserialize a module/object pickle; load tensors and primitive manifest only.
    checkpoint = torch.load(io.BytesIO(content), map_location="cpu", weights_only=True)
    if not isinstance(checkpoint, dict) or checkpoint.get("format_version") != FORMAT_VERSION:
        raise ValueError("Unsupported muzzle checkpoint format")
    if checkpoint.get("architecture") != ARCHITECTURE:
        raise ValueError("Unsupported muzzle checkpoint architecture")
    classes = checkpoint.get("classes")
    if (
        not isinstance(classes, list)
        or not 2 <= len(classes) <= 100
        or any(not isinstance(name, str) or not name or len(name) > 100 for name in classes)
        or classes[0] != "__background__"
        or len(set(classes)) != len(classes)
    ):
        raise ValueError("Invalid checkpoint classes")
    state = checkpoint.get("state_dict")
    if (
        not isinstance(state, dict)
        or not state
        or any(
            not isinstance(key, str) or not isinstance(value, torch.Tensor) for key, value in state.items()
        )
    ):
        raise ValueError("Invalid checkpoint state dictionary")
    model = build_model(len(classes), 320)
    model.load_state_dict(state, strict=True)
    return MuzzleRuntime(model, classes)
