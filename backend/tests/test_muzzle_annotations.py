import hashlib
import json
from uuid import uuid4

import cv2
import numpy as np
import pytest
from sqlalchemy import select
from test_api import post
from tools.export_muzzle_coco import export_coco
from tools.train_muzzle import metrics, verified_samples

from app.main import app
from app.models.capture import Capture
from app.models.muzzle_annotation import MuzzleAnnotation


def test_admin_only_box_revisions_replay_and_original_integrity(client, metadata, jpeg, db_session):
    response = post(client, metadata, jpeg)
    assert response.status_code == 201, response.text
    capture = response.json()
    path = f"/panel/photos/{capture['id']}/annotate"
    body = {"request_id": str(uuid4()), "expected_revision": 0, "box": [100, 100, 400, 320]}
    assert client.get(path).status_code == 403
    assert client.post(path, json=body).status_code == 403
    client.headers["Authorization"] = "Bearer test-admin"
    assert "Tumshuqni belgilash" in client.get(path).text
    assert "Разметить морду" in client.get(f"{path}?lang=ru").text
    assert client.post(path, json={**body, "box": [-1, 100, 400, 320]}).status_code == 422
    first = client.post(path, json=body)
    assert first.status_code == 201, first.text
    assert client.post(path, json=body).json() == first.json()
    assert client.post(path, json={**body, "box": [200, 100, 400, 320]}).status_code == 409
    assert client.post(path, json={**body, "request_id": str(uuid4())}).status_code == 409
    second = {**body, "request_id": str(uuid4()), "expected_revision": 1, "box": [120, 100, 390, 310]}
    assert client.post(path, json=second).json()["revision"] == 2
    rows = db_session.scalars(select(MuzzleAnnotation).order_by(MuzzleAnnotation.revision)).all()
    assert [(row.revision, row.box, row.actor_id) for row in rows] == [
        (1, body["box"], "admin-1"),
        (2, second["box"], "admin-1"),
    ]
    original = app.state.settings.storage_root / capture["file_path"]
    assert hashlib.sha256(original.read_bytes()).hexdigest() == rows[0].original_sha256
    original.write_bytes(b"corrupted test fixture")
    assert client.get(path).status_code == 409
    assert client.post(path, json=body).status_code == 409


def test_coco_export_and_import_enforce_animal_disjoint_evidence(
    client, metadata, db_session, config, tmp_path
):
    for index in range(5):
        client.headers["Authorization"] = "Bearer test-operator"
        pixels = np.random.default_rng(index).integers(50, 200, (480, 640, 3), dtype=np.uint8)
        content = cv2.imencode(".jpg", pixels)[1].tobytes()
        result = post(client, {**metadata, "animal_id": f"SYN-{min(index, 3)}"}, content)
        assert result.status_code == 201, result.text
        client.headers["Authorization"] = "Bearer test-admin"
        label = client.post(
            f"/panel/photos/{result.json()['id']}/annotate",
            json={
                "request_id": str(uuid4()),
                "expected_revision": 0,
                "box": [130, 110, 390, 330],
            },
        )
        assert label.status_code == 201, label.text
    root = tmp_path / "synthetic-coco"
    report = export_coco(db_session, app.state.settings.storage_root, root, config, "synthetic")
    assert sum(split["images"] for split in report["splits"].values()) == 5
    name, samples = verified_samples(root)
    assert name == "muzzle"
    IDs = [animal for partition in samples.values() for _, _, animal in partition]
    assert len(IDs) == 5 and len(set(IDs)) == 4
    validation = root / "validation.json"
    doc = json.loads(validation.read_text("utf-8"))
    doc["images"][0]["animal_id"] = samples["train"][0][2]
    validation.write_text(json.dumps(doc), encoding="utf-8")
    with pytest.raises(ValueError, match="split leakage"):
        verified_samples(root)
    assert len(db_session.scalars(select(Capture)).all()) == 5


def test_metric_denominators_count_duplicate_predictions_as_false_positives():
    truth = [[0, 0, 10, 10], [0, 0, 10, 10]]
    report = metrics(truth, [(0.99, 0, truth[0]), (0.8, 0, truth[0]), (0.4, 1, truth[1])], 0.5)
    assert (report["tp"], report["fp"], report["fn"]) == (1, 1, 1)
    assert report["precision_iou50"] == report["recall_iou50"] == 0.5
    assert report["ap50"] == pytest.approx((51 + 50 * (2 / 3)) / 101)
    assert metrics(truth, [], 0.5)["precision_iou50"] is None
