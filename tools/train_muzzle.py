"""Train a local single-class muzzle detector and report held-out COCO-style metrics."""

import argparse
import hashlib
import json
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "backend"))

from app.services.muzzle_annotations import validate_box
from app.services.muzzle_model import ARCHITECTURE, FORMAT_VERSION, build_model

SPLITS = ("train", "validation", "test")


def verified_samples(root: Path):
    if not (root / "complete.json").is_file():
        raise ValueError("Dataset export did not complete")
    animal_splits, digest_splits, image_ids = {}, {}, set()
    class_name = None
    samples = {}
    for split in SPLITS:
        doc = json.loads((root / f"{split}.json").read_text("utf-8"))
        categories = doc["categories"]
        if len(categories) != 1 or categories[0]["id"] != 1:
            raise ValueError("Expected exactly one foreground class with ID 1")
        name = categories[0]["name"]
        if (
            not isinstance(name, str)
            or not name
            or name == "__background__"
            or (class_name and name != class_name)
        ):
            raise ValueError("Dataset class must be consistent across splits")
        class_name = name
        annotations = {row["image_id"]: row for row in doc["annotations"]}
        if len(annotations) != len(doc["annotations"]) or len(annotations) != len(doc["images"]):
            raise ValueError("Expected exactly one reviewed muzzle box per image")
        samples[split] = []
        for row in doc["images"]:
            image_id, animal_id = row["id"], row["animal_id"]
            if image_id in image_ids or animal_splits.setdefault(animal_id, split) != split:
                raise ValueError("Duplicate image ID or animal identity split leakage")
            image_ids.add(image_id)
            for digest in (row["sha256"], row["pixel_sha256"]):
                if digest_splits.setdefault(digest, split) != split:
                    raise ValueError("Identical image leaks across splits")
            folder = (root / split).resolve()
            path = (folder / row["file_name"]).resolve()
            if not folder.is_relative_to(root.resolve()) or not path.is_relative_to(folder):
                raise ValueError("Unsafe dataset file path")
            if hashlib.sha256(path.read_bytes()).hexdigest() != row["sha256"]:
                raise ValueError("Dataset file hash differs from export")
            with Image.open(path) as image:
                if image.size != (row["width"], row["height"]):
                    raise ValueError("Changed image dimensions")
            annotation = annotations[image_id]
            if annotation["category_id"] != 1 or annotation["iscrowd"] != 0:
                raise ValueError("Invalid muzzle annotation category")
            x, y, width, height = annotation["bbox"]
            box = [x, y, x + width, y + height]
            validate_box(box, row["width"], row["height"])
            samples[split].append((path, box, animal_id))
        if not samples[split]:
            raise ValueError(f"Empty {split} split")
    return class_name, samples


def iou(a, b):
    intersection = max(0, min(a[2], b[2]) - max(a[0], b[0])) * max(0, min(a[3], b[3]) - max(a[1], b[1]))
    return intersection / ((a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - intersection)


def metrics(truth, predictions, confidence):
    detections = sorted(predictions, key=lambda record: -record[0])
    aps = []
    for threshold in (n / 100 for n in range(50, 100, 5)):
        matched = set()
        precision = []
        recalls = []
        cutoff_tp = 0
        for position, (score, index, box) in enumerate(detections, 1):
            if index not in matched and iou(truth[index], box) >= threshold:
                matched.add(index)
                cutoff_tp += score >= confidence
            precision.append(len(matched) / position)
            recalls.append(len(matched) / len(truth))
        # Precision envelope yields COCO-style 101-point interpolated AP.
        for i in range(len(precision) - 2, -1, -1):
            precision[i] = max(precision[i], precision[i + 1])
        aps.append(
            sum(
                next((p for p, r in zip(precision, recalls, strict=True) if r >= n / 100), 0)
                for n in range(101)
            )
            / 101
        )
        if threshold == 0.5:
            tp = cutoff_tp
    predicted = sum(score >= confidence for score, _, _ in detections)
    return {
        "confidence_cutoff": confidence,
        "precision_iou50": tp / predicted if predicted else None,
        "recall_iou50": tp / len(truth),
        "tp": tp,
        "fp": predicted - tp,
        "fn": len(truth) - tp,
        "predicted_at_cutoff": predicted,
        "ground_truth_boxes": len(truth),
        "ap50": aps[0],
        "map50_95": sum(aps) / len(aps),
    }


def tensor_image(path, torch, device):
    with Image.open(path) as image:
        pixels = np.array(image.convert("RGB"))
    return torch.from_numpy(pixels).permute(2, 0, 1).to(device=device, dtype=torch.float32).div(255)


def train(args):
    import torch

    torch.manual_seed(args.seed)
    torch.set_num_threads(args.threads)
    device = torch.device(
        "cuda"
        if args.device == "auto" and torch.cuda.is_available()
        else "cpu"
        if args.device == "auto"
        else args.device
    )
    name, samples = verified_samples(args.dataset)
    args.output.mkdir(parents=True, exist_ok=False)
    model = build_model(2, args.image_size).to(device)
    optimizer = torch.optim.SGD(model.parameters(), lr=args.lr, momentum=0.9, weight_decay=0.0005)
    rng = random.Random(args.seed)
    loss_values = []
    for _ in range(args.epochs):
        model.train()
        order = samples["train"].copy()
        rng.shuffle(order)
        for path, box, _ in order:
            image = tensor_image(path, torch, device)
            targets = {
                "boxes": torch.tensor([box], dtype=torch.float32, device=device),
                "labels": torch.ones(1, dtype=torch.int64, device=device),
            }
            loss = sum(model([image], [targets]).values())
            if not math.isfinite(float(loss.detach())):
                raise ValueError("Training returned non-finite loss")
            optimizer.zero_grad(set_to_none=True)
            loss.backward()
            optimizer.step()
            loss_values.append(float(loss.detach()))
    model.eval()
    checkpoint = args.output / "fasterrcnn-muzzle.pt"
    torch.save(
        {
            "format_version": FORMAT_VERSION,
            "architecture": ARCHITECTURE,
            "classes": ["__background__", name],
            "state_dict": model.cpu().state_dict(),
            "dataset_kind": args.dataset_kind,
        },
        checkpoint,
    )
    model.to(device)
    report = {
        "dataset_kind": args.dataset_kind,
        "architecture": ARCHITECTURE,
        "device": str(device),
        "checkpoint_sha256": hashlib.sha256(checkpoint.read_bytes()).hexdigest(),
        "dataset_manifest_sha256": {
            split: hashlib.sha256((args.dataset / f"{split}.json").read_bytes()).hexdigest()
            for split in SPLITS
        },
        "training": {
            "epochs": args.epochs,
            "steps": len(loss_values),
            "seed": args.seed,
            "image_size": args.image_size,
            "images": len(samples["train"]),
            "last_loss": loss_values[-1],
        },
    }
    for split in ("validation", "test"):
        truth, predictions, animals = [], [], set()
        with torch.inference_mode():
            for index, (path, box, animal_id) in enumerate(samples[split]):
                truth.append(box)
                animals.add(animal_id)
                result = model([tensor_image(path, torch, device)])[0]
                predictions.extend(
                    (score, index, pred)
                    for score, label, pred in zip(
                        result["scores"].tolist(),
                        result["labels"].tolist(),
                        result["boxes"].tolist(),
                        strict=True,
                    )
                    if label == 1 and pred[0] < pred[2] and pred[1] < pred[3]
                )
        report[split] = metrics(truth, predictions, args.confidence) | {
            "images": len(truth),
            "animals": len(animals),
        }
    (args.output / "metrics.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dataset", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--dataset-kind", choices=["field", "synthetic-only"], required=True)
    parser.add_argument("--device", choices=["auto", "cpu", "cuda"], default="auto")
    parser.add_argument("--epochs", type=int, default=1)
    parser.add_argument("--image-size", type=int, default=640)
    parser.add_argument("--threads", type=int, default=2)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--lr", type=float, default=0.001)
    parser.add_argument("--confidence", type=float, default=0.5)
    args = parser.parse_args()
    if (
        min(args.threads, args.epochs) < 1
        or not 128 <= args.image_size <= 2048
        or not 0 <= args.confidence <= 1
        or not 0 < args.lr < 1
    ):
        parser.error("Invalid training parameters")
    print(json.dumps(train(args)))


if __name__ == "__main__":
    main()
