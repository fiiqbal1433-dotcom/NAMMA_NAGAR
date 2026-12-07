"""Reusable Blender 4.5 LTS background GLB exporter and validator.

Usage:
    blender --background C:\\NAMMA_NAGAR\\TESTS\\tmp\\test_scene.blend --python C:\\NAMMA_NAGAR\\AUTOMATION\\blender_export_glb.py -- --output C:\\NAMMA_NAGAR\\TESTS\\tmp\\test_scene.glb
"""

import argparse
import json
import struct
import sys
from pathlib import Path

import bpy


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="Export open .blend scene to GLB and validate binary glTF.")
    parser.add_argument("--output", required=True, help="Output .glb path")
    return parser.parse_args(argv)


def validate_glb(glb_path: Path):
    data = glb_path.read_bytes()
    if len(data) < 20:
        raise ValueError(f"GLB too small: {len(data)} bytes")
    magic, version, total_length = struct.unpack("<4sII", data[:12])
    if magic != b"glTF":
        raise ValueError(f"Invalid GLB magic header: {magic!r}")
    if version != 2:
        raise ValueError(f"Unsupported glTF version: {version}")
    if total_length != len(data):
        raise ValueError(f"GLB length mismatch: header={total_length}, file={len(data)}")

    chunk_len, chunk_type = struct.unpack("<I4s", data[12:20])
    if chunk_type != b"JSON":
        raise ValueError(f"First GLB chunk is not JSON: {chunk_type!r}")
    gltf_json = json.loads(data[20 : 20 + chunk_len].decode("utf-8"))
    summary = {
        "bytes": len(data),
        "meshes": len(gltf_json.get("meshes", [])),
        "materials": len(gltf_json.get("materials", [])),
        "nodes": len(gltf_json.get("nodes", [])),
        "cameras": len(gltf_json.get("cameras", [])),
        "extensions_used": gltf_json.get("extensionsUsed", []),
    }
    if summary["meshes"] < 1:
        raise ValueError("Exported GLB contains zero meshes")
    return summary


def main():
    args = parse_args()
    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
        export_lights=True,
        export_cameras=True,
        export_yup=True,
    )
    summary = validate_glb(out_path)
    print(f"GLB_EXPORTED_AND_VERIFIED: {out_path} -> {json.dumps(summary)}")


if __name__ == "__main__":
    main()
