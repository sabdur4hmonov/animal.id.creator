import hashlib
from types import SimpleNamespace

import numpy as np
import pytest

from app.services import detection
from app.services.detection import DetectionUnavailable, FramingError, NoseDetector, crop_box


def test_missing_model_is_pending(tmp_path, sharp, config):
    assert NoseDetector(tmp_path).detect(sharp, config) is None


def test_checkpoint_directory_is_reported_unavailable(tmp_path, sharp, config):
    (tmp_path / config.model.checkpoint).mkdir(parents=True)
    with pytest.raises(DetectionUnavailable, match="not a regular file"):
        NoseDetector(tmp_path).detect(sharp, config)


def test_torchvision_prefilter_does_not_truncate_configured_low_scores(sharp, monkeypatch):
    import sys
    from contextlib import nullcontext

    from app.services.muzzle_model import MuzzleRuntime

    class Tensor:
        def __init__(self, values):
            self.values = values

        def detach(self):
            return self

        cpu = detach

        def numpy(self):
            return self.values

    monkeypatch.setitem(
        sys.modules,
        "torch",
        SimpleNamespace(
            float32=np.float32,
            inference_mode=nullcontext,
            from_numpy=lambda _: SimpleNamespace(to=lambda **_: SimpleNamespace(div=lambda _: None)),
        ),
    )

    class SyntheticRoi:
        transform = SimpleNamespace()
        roi_heads = SimpleNamespace(score_thresh=0.05)

        def eval(self):
            return self

        def __call__(self, _):
            scores = np.array([0.01, 0.005], dtype=np.float32)
            selected = scores > self.roi_heads.score_thresh
            return [
                {
                    "boxes": Tensor(np.ones((int(selected.sum()), 4))),
                    "labels": Tensor(np.ones(2, dtype=int)[selected]),
                    "scores": Tensor(scores[selected]),
                }
            ]

    model = MuzzleRuntime(SyntheticRoi(), ["__background__", "muzzle"])
    assert model.predict(sharp, 320, confidence=0.01)["scores"].tolist() == pytest.approx([0.01])


def test_crop_padding(sharp, config):
    crop, bounds = crop_box(sharp, [200, 140, 400, 340], config.crop)
    assert bounds == [180, 120, 420, 360]
    np.testing.assert_array_equal(crop, sharp[120:360, 180:420])


@pytest.mark.parametrize("box", [[0, 0, 200, 200], [200, 200, 210, 210], [500, 100, 400, 300]])
def test_bad_framing(sharp, config, box):
    with pytest.raises(FramingError):
        crop_box(sharp, box, config.crop)


def test_model_must_have_muzzle_class(tmp_path, sharp, config, monkeypatch):
    path = tmp_path / config.model.checkpoint
    path.parent.mkdir(parents=True)
    path.write_bytes(b"test checkpoint placeholder")
    monkeypatch.setattr(detection, "load_checkpoint", lambda _: SimpleNamespace(names={1: "cow"}))
    with pytest.raises(DetectionUnavailable, match="configured muzzle class"):
        NoseDetector(tmp_path).detect(sharp, config)


def synthetic_model():
    # Mock tensors/inference only; no real checkpoint or animal accuracy is implied.
    return SimpleNamespace(
        names={0: "__background__", 1: "muzzle"},
        predict=lambda *args: {
            "boxes": np.array([[200, 140, 400, 340]]),
            "labels": np.array([1]),
            "scores": np.array([0.9]),
        },
    )


@pytest.mark.parametrize(
    ("labels", "scores", "failure"),
    [
        ([2, 1], [0.99, 0.49], "no_muzzle_detected"),
        ([1, 1], [0.50, 0.91], "multiple_muzzles_detected"),
        ([1, 2], [0.50, 0.99], None),
    ],
)
def test_select_configured_class_and_threshold(tmp_path, sharp, config, monkeypatch, labels, scores, failure):
    path = tmp_path / config.model.checkpoint
    path.parent.mkdir(parents=True)
    path.write_bytes(b"synthetic fixture")

    def predict(image, image_size, confidence):
        assert image is sharp and image_size == config.model.image_size
        assert confidence == config.model.confidence
        return {"boxes": [[200, 140, 400, 340], [220, 180, 420, 380]], "labels": labels, "scores": scores}

    model = SimpleNamespace(names={0: "__background__", 1: "muzzle", 2: "cow"}, predict=predict)
    monkeypatch.setattr(detection, "load_checkpoint", lambda _: model)
    detector = NoseDetector(tmp_path)
    if failure:
        with pytest.raises(FramingError, match=failure):
            detector.detect(sharp, config)
    else:
        assert detector.detect(sharp, config).metadata["confidence"] == pytest.approx(config.model.confidence)


def test_corrupt_existing_checkpoint_is_unavailable(tmp_path, sharp, config):
    path = tmp_path / config.model.checkpoint
    path.parent.mkdir(parents=True)
    path.write_bytes(b"not a tensor checkpoint")
    with pytest.raises(DetectionUnavailable, match="could not be loaded"):
        NoseDetector(tmp_path).detect(sharp, config)


def test_checkpoint_changed_during_load_is_not_cached(tmp_path, sharp, config, monkeypatch):
    path = tmp_path / config.model.checkpoint
    path.parent.mkdir(parents=True)
    path.write_bytes(b"old synthetic weights")

    def changing_loader(*args, **kwargs):
        model = synthetic_model()
        path.write_bytes(b"replacement synthetic weights")
        return model

    monkeypatch.setattr(detection, "load_checkpoint", changing_loader)
    detector = NoseDetector(tmp_path)
    with pytest.raises(DetectionUnavailable, match="changed while loading"):
        detector.detect(sharp, config)
    assert detector._models == {}
    monkeypatch.setattr(detection, "load_checkpoint", lambda _: synthetic_model())
    result = detector.detect(sharp, config)
    assert result.metadata["checkpoint_sha256"] == hashlib.sha256(path.read_bytes()).hexdigest()


def test_checkpoint_replacements_evict_old_weights_and_record_loaded_digest(
    tmp_path, sharp, config, monkeypatch
):
    path = tmp_path / config.model.checkpoint
    path.parent.mkdir(parents=True)
    calls = []

    def loader(*args, **kwargs):
        calls.append(path.read_bytes())
        return synthetic_model()

    monkeypatch.setattr(detection, "load_checkpoint", loader)
    detector = NoseDetector(tmp_path)
    for content in [b"synthetic 1", b"synthetic weights 2", b"synthetic weights version 3"]:
        path.write_bytes(content)
        for _ in range(2):
            result = detector.detect(sharp, config)
            assert result.metadata["checkpoint_sha256"] == hashlib.sha256(content).hexdigest()
        assert len(detector._models) == 1
    assert len(calls) == 3
