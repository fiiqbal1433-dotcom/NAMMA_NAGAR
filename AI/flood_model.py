"""NAMMA NAGAR: Monsoon Week - flood-risk model.

Generates SYNTHETIC training data from a simple physics-style rule, trains a small
MLP, and exports it to ONNX (standard tensor ops only) and OpenVINO IR (FP16).

Run:  .venv\\Scripts\\python.exe AI\\flood_model.py
Out:  AI/models/flood_risk.onnx, AI/models/flood_risk.xml/.bin, AI/models/metrics.json

The data is synthetic and must be labelled as such in the game and pitch.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np

MODELS_DIR = Path(__file__).resolve().parent / "models"

# Order matters: Godot sends features in exactly this order.
FEATURES = [
    "rain_mm_hr",      # 0..120
    "drain_capacity",  # 0..1   (1 = clean, full-capacity drain)
    "waste_load",      # 0..1   (plastic/garbage blocking inlets)
    "paved_fraction",  # 0..1   (impervious surface)
    "elevation_rel",   # -1..1  (negative = low-lying)
    "upstream_inflow", # 0..1   (water arriving from neighbours / lake)
    "lake_distance",   # 0..1   (0 = on the lake edge)
    "barrier",         # 0 or 1 (sandbags on this tile)
]
N_FEATURES = len(FEATURES)
RISK_OFFSET = 0.45


def sample_features(n: int, rng: np.random.Generator) -> np.ndarray:
    x = np.empty((n, N_FEATURES), dtype=np.float32)
    x[:, 0] = rng.gamma(2.0, 15.0, n).clip(0, 120)  # skewed: mostly light, some cloudbursts
    x[:, 1] = rng.uniform(0, 1, n)
    x[:, 2] = rng.beta(2, 3, n)
    x[:, 3] = rng.beta(4, 2, n)  # Bengaluru wards are mostly paved
    x[:, 4] = rng.uniform(-1, 1, n)
    x[:, 5] = rng.beta(1.5, 4, n)
    x[:, 6] = rng.uniform(0, 1, n)
    x[:, 7] = (rng.uniform(0, 1, n) < 0.1).astype(np.float32)
    return x


def ground_truth_risk(x: np.ndarray) -> np.ndarray:
    """Physics-style rule the MLP learns. Returns risk in [0, 1]."""
    rain = x[:, 0] / 120.0
    drain, waste, paved, elev, inflow, lake, barrier = (x[:, i] for i in range(1, 8))

    effective_drain = drain * (1.0 - 0.7 * waste)          # waste chokes drains
    runoff = rain * (0.25 + 0.75 * paved)                   # paving turns rain into runoff
    inflow_eff = inflow * (1.0 - 0.75 * barrier)            # sandbags block most inflow
    lake_push = 0.5 * (1.0 - lake) * rain                   # lake overflows in heavy rain
    low_ground = 0.35 * (-elev)                             # water pools in low spots

    excess = runoff + 0.6 * inflow_eff + lake_push + low_ground - 0.75 * effective_drain
    # Offset 0.45 calibrated for gameplay (2026-12-07): a 45 mm/hr day floods ~15% of an
    # untouched ward, a 110 mm/hr cloudburst ~85%. GAME/scripts/ward.gd fallback_risk must match.
    return 1.0 / (1.0 + np.exp(-6.0 * (excess - RISK_OFFSET)))


def make_dataset(n: int, seed: int = 42) -> tuple[np.ndarray, np.ndarray]:
    rng = np.random.default_rng(seed)
    x = sample_features(n, rng)
    y = ground_truth_risk(x) + rng.normal(0, 0.03, n)  # sensor-style noise
    return x, y.clip(0, 1).astype(np.float32)


def train(n: int = 50_000, seed: int = 42):
    from sklearn.model_selection import train_test_split
    from sklearn.neural_network import MLPRegressor
    from sklearn.pipeline import make_pipeline
    from sklearn.preprocessing import StandardScaler

    x, y = make_dataset(n, seed)
    x_tr, x_te, y_tr, y_te = train_test_split(x, y, test_size=0.2, random_state=seed)
    model = make_pipeline(
        StandardScaler(),
        MLPRegressor(hidden_layer_sizes=(32, 32), max_iter=300, early_stopping=True, random_state=seed),
    )
    model.fit(x_tr, y_tr)
    pred = model.predict(x_te).clip(0, 1)
    mae = float(np.abs(pred - y_te).mean())
    # "High risk" = risk >= 0.5; accuracy of that call is what the player sees on the heatmap.
    acc = float(((pred >= 0.5) == (y_te >= 0.5)).mean())
    return model, {"samples": n, "test_mae": round(mae, 4), "high_risk_accuracy": round(acc, 4)}


def fold_scaler(pipeline):
    """Fold StandardScaler into the MLP's first layer so ONNX has only MatMul/Add/Relu.

    skl2onnx exports StandardScaler as ai.onnx.ml.Scaler, which OpenVINO cannot convert.
    (x - mu) / s @ W + b  ==  x @ (W / s[:, None]) + (b - (mu / s) @ W)
    """
    import copy

    scaler, mlp = pipeline[0], copy.deepcopy(pipeline[-1])
    w, b = mlp.coefs_[0], mlp.intercepts_[0]
    mlp.coefs_[0] = w / scaler.scale_[:, None]
    mlp.intercepts_[0] = b - (scaler.mean_ / scaler.scale_) @ w
    return mlp


def export(model, out_dir: Path = MODELS_DIR) -> dict:
    import openvino as ov
    from skl2onnx import to_onnx
    from skl2onnx.common.data_types import FloatTensorType

    out_dir.mkdir(parents=True, exist_ok=True)
    onnx_path = out_dir / "flood_risk.onnx"
    mlp = fold_scaler(model)
    # Dynamic batch so Godot can send the whole 32x32 grid (1024 tiles) at once.
    onx = to_onnx(mlp, initial_types=[("features", FloatTensorType([None, N_FEATURES]))], target_opset=17)
    onnx_path.write_bytes(onx.SerializeToString())

    ir_path = out_dir / "flood_risk.xml"
    ov.save_model(ov.convert_model(str(onnx_path)), str(ir_path), compress_to_fp16=True)
    return {"onnx": onnx_path.name, "ir": ir_path.name}


def main() -> None:
    model, metrics = train()
    metrics.update(export(model))
    metrics["features"] = FEATURES
    metrics["data"] = "synthetic (physics-style rule + noise), not real BBMP data"
    (MODELS_DIR / "metrics.json").write_text(json.dumps(metrics, indent=2))
    print(json.dumps(metrics, indent=2))


if __name__ == "__main__":
    main()
