"""Export latest verified annotations to animal-disjoint COCO datasets."""

import argparse
import hashlib
import json
import sys
from pathlib import Path

from sqlalchemy import create_engine, func, select
from sqlalchemy.orm import Session

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "backend"))

from app.core.settings import get_settings
from app.core.species import Species, load_species_configs
from app.models.capture import Capture
from app.models.muzzle_annotation import MuzzleAnnotation
from app.services.muzzle_annotations import annotated_original, validate_box

SPLITS = ("train", "validation", "test")


def split_animals(animals: set[str], seed: str) -> dict[str, str]:
    if len(animals) < 3:
        raise ValueError("At least three distinct annotated animals are required for disjoint splits")
    ordered = sorted(animals, key=lambda animal: hashlib.sha256(f"{seed}\0{animal}".encode()).digest())
    holdout = max(1, len(animals) // 5)
    return {
        animal: "test" if i < holdout else "validation" if i < 2 * holdout else "train"
        for i, animal in enumerate(ordered)
    }


def export_coco(session, storage: Path, destination: Path, config, seed: str) -> dict:
    latest = (
        select(MuzzleAnnotation.capture_id, func.max(MuzzleAnnotation.revision).label("revision"))
        .group_by(MuzzleAnnotation.capture_id)
        .subquery()
    )
    rows = session.execute(
        select(Capture, MuzzleAnnotation)
        .join(MuzzleAnnotation, MuzzleAnnotation.capture_id == Capture.id)
        .join(latest, (latest.c.capture_id == Capture.id) & (latest.c.revision == MuzzleAnnotation.revision))
        .where(Capture.species == config.species)
        .order_by(Capture.animal_id, Capture.id)
    ).all()
    splits = split_animals({capture.animal_id for capture, _ in rows}, seed)
    seen = {}
    for capture, annotation in rows:
        if (
            not capture.pixel_sha256
            or not capture.stored_sha256
            or annotation.original_sha256 != capture.stored_sha256
        ):
            raise ValueError("Selected annotation must have verified original and pixel hashes")
        for digest in (capture.pixel_sha256, capture.stored_sha256):
            previous = seen.setdefault(digest, capture.animal_id)
            if previous != capture.animal_id:
                raise ValueError(
                    "Identical image is labeled with more than one animal ID; review before export"
                )
    destination.mkdir(parents=True, exist_ok=False)
    docs = {
        split: {"images": [], "annotations": [], "categories": [{"id": 1, "name": config.model.class_name}]}
        for split in SPLITS
    }
    for split in SPLITS:
        (destination / split).mkdir()
    for index, (capture, annotation) in enumerate(rows, 1):
        split = splits[capture.animal_id]
        content, width, height = annotated_original(storage, capture)
        validate_box(annotation.box, width, height)
        x, y, right, bottom = annotation.box
        file_name = f"{index:08}.jpg"
        (destination / split / file_name).write_bytes(content)
        docs[split]["images"].append(
            {
                "id": index,
                "file_name": file_name,
                "width": width,
                "height": height,
                "animal_id": capture.animal_id,
                "sha256": capture.stored_sha256,
                "pixel_sha256": capture.pixel_sha256,
            }
        )
        docs[split]["annotations"].append(
            {
                "id": index,
                "image_id": index,
                "category_id": 1,
                "bbox": [x, y, right - x, bottom - y],
                "area": (right - x) * (bottom - y),
                "iscrowd": 0,
                "source_revision": annotation.id,
            }
        )
    report = {"species": config.species.value, "seed": seed, "splits": {}}
    for split, doc in docs.items():
        (destination / f"{split}.json").write_text(json.dumps(doc, indent=2), encoding="utf-8")
        report["splits"][split] = {
            "images": len(doc["images"]),
            "animals": len({row["animal_id"] for row in doc["images"]}),
        }
    (destination / "complete.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--species", default="cattle", choices=[species.value for species in Species])
    parser.add_argument("--seed", required=True, help="Record the immutable split seed with each dataset")
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    settings = get_settings()
    config = load_species_configs(settings.species_config_dir)[Species(args.species)]
    if not config.enabled:
        parser.error("Species is disabled")
    with Session(create_engine(settings.database_url)) as session:
        print(json.dumps(export_coco(session, settings.storage_root, args.output, config, args.seed)))


if __name__ == "__main__":
    main()
