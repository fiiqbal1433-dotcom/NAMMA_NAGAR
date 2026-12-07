"""Reusable Blender 4.5 LTS background model/scene generator.

Usage:
    blender --background --python C:\\NAMMA_NAGAR\\AUTOMATION\\blender_generate.py -- --output C:\\NAMMA_NAGAR\\TESTS\\tmp\\test_scene.blend
"""

import argparse
import math
import sys
from pathlib import Path

import bpy


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="Generate a procedural Blender 3D test scene.")
    parser.add_argument("--output", required=True, help="Output .blend file path")
    parser.add_argument("--name", default="NammaNagar_TestScene", help="Scene/root collection prefix")
    return parser.parse_args(argv)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_material(name: str, base_color, metallic: float = 0.0, roughness: float = 0.5, emission=None):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nodes.new(type="ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = 2.0
    return mat


def build_test_scene(prefix: str):
    clear_scene()

    # Materials
    mat_ground = make_pbr_material(f"{prefix}_Asphalt", (0.12, 0.14, 0.16, 1.0), metallic=0.0, roughness=0.85)
    mat_kiosk = make_pbr_material(f"{prefix}_BrushedMetal", (0.25, 0.45, 0.72, 1.0), metallic=0.75, roughness=0.3)
    mat_beacon = make_pbr_material(
        f"{prefix}_CivicGlow",
        (0.1, 0.85, 0.65, 1.0),
        metallic=0.1,
        roughness=0.2,
        emission=(0.1, 0.85, 0.65, 1.0),
    )

    # Ground plane
    bpy.ops.mesh.primitive_plane_add(size=10.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = f"{prefix}_Ground"
    ground.data.materials.append(mat_ground)

    # Kiosk pedestal
    bpy.ops.mesh.primitive_cube_add(size=1.6, location=(0.0, 0.0, 0.8))
    pedestal = bpy.context.active_object
    pedestal.name = f"{prefix}_KioskPedestal"
    pedestal.scale = (1.0, 1.0, 0.5)
    pedestal.data.materials.append(mat_kiosk)

    # Signal pillar
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.22, depth=2.2, location=(0.0, 0.0, 2.3))
    pillar = bpy.context.active_object
    pillar.name = f"{prefix}_BeaconPillar"
    pillar.data.materials.append(mat_kiosk)

    # Glowing AI node orb
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=0.38, location=(0.0, 0.0, 3.85))
    orb = bpy.context.active_object
    orb.name = f"{prefix}_AINodeOrb"
    orb.data.materials.append(mat_beacon)

    # Sun light
    sun_data = bpy.data.lights.new(name=f"{prefix}_Sun", type="SUN")
    sun_data.energy = 3.0
    sun_obj = bpy.data.objects.new(name=f"{prefix}_Sun", object_data=sun_data)
    sun_obj.location = (5.0, -5.0, 8.0)
    sun_obj.rotation_euler = (math.radians(45), math.radians(15), math.radians(30))
    bpy.context.collection.objects.link(sun_obj)

    # Point light near beacon
    pt_data = bpy.data.lights.new(name=f"{prefix}_BeaconLight", type="POINT")
    pt_data.energy = 80.0
    pt_data.color = (0.2, 0.95, 0.75)
    pt_obj = bpy.data.objects.new(name=f"{prefix}_BeaconLight", object_data=pt_data)
    pt_obj.location = (0.0, 0.0, 4.3)
    bpy.context.collection.objects.link(pt_obj)

    # Camera
    cam_data = bpy.data.cameras.new(name=f"{prefix}_Camera")
    cam_obj = bpy.data.objects.new(name=f"{prefix}_Camera", object_data=cam_data)
    cam_obj.location = (6.0, -6.0, 4.5)
    cam_obj.rotation_euler = (math.radians(62), 0.0, math.radians(45))
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj


def main():
    args = parse_args()
    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    build_test_scene(args.name)
    bpy.ops.wm.save_as_mainfile(filepath=str(out_path))
    print(f"BLENDER_GENERATED: {out_path} (objects={len(bpy.data.objects)}, materials={len(bpy.data.materials)}, lights={len(bpy.data.lights)})")


if __name__ == "__main__":
    main()
