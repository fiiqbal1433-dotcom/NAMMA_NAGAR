"""Local flood-risk inference service for the Godot game.

Run:  .venv\\Scripts\\python.exe AI\\flood_service.py [--device CPU|GPU|NPU]
Serves on 127.0.0.1:8765 only (offline, private, nothing leaves the PC).

POST /predict  {"features": [[8 floats] x N]}  -> {"risk": [N floats], "ms": float, "device": str}
GET  /health   -> {"ok": true, "device": str, "device_name": str, "available": [...]}
POST /device   {"device": "NPU"}  -> switches device (recompiles), same response as /health

One device compiled at a time (see benchmark.py note on multi-GPU teardown crash).
"""
from __future__ import annotations

import argparse
import threading
import time
from pathlib import Path

import numpy as np
import openvino as ov
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

MODEL_XML = Path(__file__).resolve().parent / "models" / "flood_risk.xml"
N_FEATURES = 8
GRID_TILES = 32 * 32


class Engine:
    def __init__(self, device: str):
        self.core = ov.Core()
        self.lock = threading.Lock()
        self.load(device)

    def load(self, device: str) -> None:
        if device not in self.core.available_devices:
            raise ValueError(f"{device} not available: {self.core.available_devices}")
        model = self.core.read_model(MODEL_XML)
        # Static full-grid shape: NPU needs static shapes; other devices are fine with it too.
        model.reshape({0: [GRID_TILES, N_FEATURES]})
        compiled = self.core.compile_model(model, device, {"PERFORMANCE_HINT": "LATENCY"})
        with self.lock:
            self.request = compiled.create_infer_request()
            self.device = device
            self.device_name = self.core.get_property(device, "FULL_DEVICE_NAME").strip()

    def predict(self, x: np.ndarray) -> tuple[np.ndarray, float]:
        n = len(x)
        if n > GRID_TILES:
            raise ValueError(f"max {GRID_TILES} tiles per call")
        padded = np.zeros((GRID_TILES, N_FEATURES), dtype=np.float32)
        padded[:n] = x
        with self.lock:
            t = time.perf_counter()
            out = self.request.infer({0: padded})
            ms = (time.perf_counter() - t) * 1000
        risk = np.asarray(next(iter(out.values()))).reshape(-1)[:n]
        return risk.clip(0.0, 1.0), ms

    def info(self) -> dict:
        return {"ok": True, "device": self.device, "device_name": self.device_name,
                "available": self.core.available_devices}


class PredictIn(BaseModel):
    features: list[list[float]]


class DeviceIn(BaseModel):
    device: str


def create_app(device: str = "CPU") -> FastAPI:
    engine = Engine(device)
    app = FastAPI(title="NAMMA NAGAR flood service")

    @app.get("/health")
    def health():
        return engine.info()

    @app.post("/device")
    def set_device(body: DeviceIn):
        try:
            engine.load(body.device)
        except Exception as e:  # unavailable device or compile failure
            raise HTTPException(400, str(e))
        return engine.info()

    @app.post("/predict")
    def predict(body: PredictIn):
        x = np.asarray(body.features, dtype=np.float32)
        if x.ndim != 2 or x.shape[1] != N_FEATURES:
            raise HTTPException(422, f"features must be N x {N_FEATURES}")
        try:
            risk, ms = engine.predict(x)
        except ValueError as e:
            raise HTTPException(422, str(e))
        return {"risk": risk.round(4).tolist(), "ms": round(ms, 4), "device": engine.device}

    return app


if __name__ == "__main__":
    import uvicorn

    p = argparse.ArgumentParser()
    p.add_argument("--device", default="CPU")
    p.add_argument("--port", type=int, default=8765)
    a = p.parse_args()
    uvicorn.run(create_app(a.device), host="127.0.0.1", port=a.port, log_level="warning")
