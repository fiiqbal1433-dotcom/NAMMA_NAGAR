"""Flood service API: health, predict on a full ward grid, input validation."""
import sys
from pathlib import Path

import numpy as np
import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "AI"))
import flood_model as fm  # noqa: E402
import flood_service as fs  # noqa: E402

pytestmark = pytest.mark.skipif(not fs.MODEL_XML.exists(), reason="run AI/flood_model.py first")


@pytest.fixture(scope="module")
def client():
    return TestClient(fs.create_app("CPU"))


def test_health(client):
    r = client.get("/health").json()
    assert r["ok"] and r["device"] == "CPU"


def test_predict_full_grid_tracks_ground_truth(client):
    x, _ = fm.make_dataset(1024, seed=5)
    r = client.post("/predict", json={"features": x.tolist()}).json()
    risk = np.array(r["risk"])
    assert risk.shape == (1024,) and r["ms"] >= 0
    assert np.abs(risk - fm.ground_truth_risk(x)).mean() < 0.06


def test_predict_partial_batch(client):
    x, _ = fm.make_dataset(10, seed=6)
    assert len(client.post("/predict", json={"features": x.tolist()}).json()["risk"]) == 10


def test_rejects_bad_shape(client):
    assert client.post("/predict", json={"features": [[1, 2, 3]]}).status_code == 422


def test_rejects_unknown_device(client):
    assert client.post("/device", json={"device": "TPU"}).status_code == 400
