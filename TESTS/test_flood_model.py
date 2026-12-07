"""Flood-risk model: scaler folding is exact, OpenVINO IR matches sklearn, physics makes sense."""
import sys
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "AI"))
import flood_model as fm  # noqa: E402


@pytest.fixture(scope="module")
def trained(tmp_path_factory):
    model, metrics = fm.train(n=8_000, seed=1)
    out = tmp_path_factory.mktemp("models")
    fm.export(model, out)
    return model, metrics, out


def test_ground_truth_physics():
    base = np.array([[60, 0.5, 0.3, 0.6, 0.0, 0.2, 0.5, 0]], dtype=np.float32)

    def risk(**changes):
        x = base.copy()
        for name, value in changes.items():
            x[0, fm.FEATURES.index(name)] = value
        return fm.ground_truth_risk(x)[0]

    r0 = risk()
    assert risk(rain_mm_hr=110) > r0          # more rain -> more risk
    assert risk(drain_capacity=1.0) < r0      # desilting helps
    assert risk(waste_load=0.0) < r0          # waste pickup helps
    assert risk(paved_fraction=0.2) < r0      # rain gardens / permeable paving help
    assert risk(elevation_rel=-1.0) > r0      # low ground floods
    assert risk(upstream_inflow=0.9, barrier=1) < risk(upstream_inflow=0.9)  # sandbags block inflow


def test_model_quality(trained):
    _, metrics, _ = trained
    assert metrics["test_mae"] < 0.06
    assert metrics["high_risk_accuracy"] > 0.93


def test_folded_mlp_matches_pipeline(trained):
    model, _, _ = trained
    x, _ = fm.make_dataset(500, seed=7)
    np.testing.assert_allclose(fm.fold_scaler(model).predict(x), model.predict(x), atol=1e-5)


def test_openvino_cpu_matches_sklearn(trained):
    import openvino as ov

    model, _, out = trained
    onnx_text = (out / "flood_risk.onnx").read_bytes()
    assert b"ai.onnx.ml" not in onnx_text  # only standard ops, OpenVINO-safe

    x, _ = fm.make_dataset(1024, seed=3)  # one full 32x32 ward grid
    compiled = ov.Core().compile_model(str(out / "flood_risk.xml"), "CPU")
    ov_pred = compiled({0: x})[0].reshape(-1)
    np.testing.assert_allclose(ov_pred, model.predict(x), atol=0.02)  # FP16 weights
