"""Read and verify the exact immutable JPEG used for annotation or dataset export."""

import hashlib
from io import BytesIO
from pathlib import Path

from PIL import Image

from app.models.capture import Capture


def annotated_original(root: Path, capture: Capture) -> tuple[bytes, int, int]:
    path = (root / capture.file_path).resolve()
    if not path.is_relative_to(root.resolve()) or not capture.stored_sha256:
        raise ValueError("Original is unavailable or unverifiable")
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != capture.stored_sha256:
        raise ValueError("Original integrity check failed")
    with Image.open(BytesIO(data)) as source:
        if source.format != "JPEG":
            raise ValueError("Stored original must be JPEG")
        width, height = source.size
        source.verify()
    return data, width, height


def validate_box(box: list[int], width: int, height: int) -> None:
    left, top, right, bottom = box
    if not (0 <= left < right <= width and 0 <= top < bottom <= height):
        raise ValueError("Box must lie within original image coordinates")
