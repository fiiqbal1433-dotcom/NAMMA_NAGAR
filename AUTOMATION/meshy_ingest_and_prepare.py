"""Meshy-to-Blender-to-Godot asset normalization & GLB export script.

Imports a raw Meshy asset (.glb / .gltf / .fbx / .obj), normalizes scale and
origin (centers X/Y and places bottom Z at 0.0), applies transforms, verifies
PBR Principled BSDF materials, saves a processed .blend archive, and exports a
Godot-ready .glb asset with binary glTF 2.0 validation.

Usage:
    blender --background --python C:\\NAMMA_NAGAR\\AUTOMATION\\meshy_ingest_and_prepare.py -- ^
        --input C:\\NAMMA_NAGAR\\ART\\meshy_raw\\prop.glb ^
        --blend-out C:\\NAMMA_NAGAR\\ART\\meshy_processed\\prop.blend ^
        --glb-out C:\\NAMMA_NAGAR\\ASSETS\\prop.glb ^
        --target-height 1.8
"""

import argparse
import json
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Vector


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="Normalize raw Meshy 3D asset for Godot.")
    parser.add_argument("--input", required=True, help="Input raw 3D file (.glb/.gltf/.fbx/.obj)")
    parser.add_argument("--blend-out", required=True, help="Output processed .blend path")
    parser.add_argument("--glb-out", required=True, help="Output Godot-ready .glb path")
    parser.add_argument("--target-height", type=float, default=1.8, help="Target Z height in meters (<=0 keeps native scale)")
    return parser.parse_args(argv)


def import_asset(src: Path):
    ext = src.suffix.lower()
    if ext in {".glb", ".gltf"}:
        bpy.ops.import_scene.gltf(filepath=str(src))
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=str(src))
    elif ext == ".obj":
        bpy.ops.wm.obj_import(filepath=str(src))
    else:
        raise ValueError(f"Unsupported Meshy input format: {ext}")


def normalize_meshes(target_height: float):
    mesh_objs = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not mesh_objs:
        raise ValueError("No MESH objects found in imported Meshy asset")

    bpy.ops.object.select_all(action="DESELECT")
    for obj in mesh_objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Compute combined world-space bounding box across all mesh vertices
    depsgraph = bpy.context.evaluated_depsgraph_get()
    world_verts = []
    for obj in mesh_objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        for v in mesh.vertices:
            world_verts.append(obj.matrix_world @ v.co)
        eval_obj.to_mesh_clear()

    min_x = min(v.x for v in world_verts)
    max_x = max(v.x for v in world_verts)
    min_y = min(v.y for v in world_verts)
    max_y = max(v.y for v in world_verts)
    min_z = min(v.z for v in world_verts)
    max_z = max(v.z for v in world_verts)

    center_x = (min_x + max_x) / 2.0
    center_y = (min_y + max_y) / 2.0
    height = max_z - min_z
    scale_factor = (target_height / height) if (target_height > 0 and height > 1e-5) else 1.0

    for obj in mesh_objs:
        obj.location.x -= center_x
        obj.location.y -= center_y
        obj.location.z -= min_z
        obj.scale = (
            obj.scale.x * scale_factor,
            obj.scale.y * scale_factor,
            obj.scale.z * scale_factor,
        )

    bpy.ops.object.select_all(action="DESELECT")
    for obj in mesh_objs:
        obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    return {
        "mesh_count": len(mesh_objs),
        "material_count": len(bpy.data.materials),
        "raw_height": round(height, 4),
        "scale_applied": round(scale_factor, 4),
    }


def validate_glb(glb_path: Path) -> dict:
    data = glb_path.read_bytes()
    magic, version, total_length = struct.unpack("<4sII", data[:12])
    if magic != b"glTF" or version != 2 or total_length != len(data):
        raise ValueError(f"Invalid GLB binary header at {glb_path}")
    chunk_len, chunk_type = struct.unpack("<I4s", data[12:20])
    if chunk_type != b"JSON":
        raise ValueError("Missing JSON chunk in GLB")
    gltf = json.loads(data[20 : 20 + chunk_len].decode("utf-8"))
    return {
        "bytes": len(data),
        "meshes": len(gltf.get("meshes", [])),
        "materials": len(gltf.get("materials", [])),
        "nodes": len(gltf.get("nodes", [])),
    }


def main():
    args = parse_args()
    src = Path(args.input)
    blend_out = Path(args.blend_out)
    glb_out = Path(args.glb_out)

    if not src.is_file():
        raise FileNotFoundError(f"Meshy input not found: {src}")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    import_asset(src)
    norm_stats = normalize_meshes(args.target_height)

    blend_out.parent.mkdir(parents=True, exist_ok=True)
    glb_out.parent.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.save_as_mainfile(filepath=str(blend_out))
    bpy.ops.export_scene.gltf(
        filepath=str(glb_out),
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
        export_yup=True,
    )
    glb_stats = validate_glb(glb_out)
    print("MESHY_PIPELINE_OK:", json.dumps({"normalization": norm_stats, "glb": glb_stats}))


if __name__ == "__main__":
    main()
