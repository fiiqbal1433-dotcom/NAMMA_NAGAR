"""Disposable Blender 4.5.10 LTS procedural modelling + PBR + texture + render + GLB test.

Simulates a ChatGPT-authored procedural 3D modelling script:
- Builds multi-part procedural geometry with bmesh + UV projection
- Generates an in-memory PNG texture packed into the .blend / .glb
- Builds PBR Principled BSDF materials (image-textured + procedural metallic/emissive)
- Configures lighting (SUN + AREA + World) and camera
- Renders a preview PNG and exports a verified GLB
"""

import argparse
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser()
    parser.add_argument("--blend-out", required=True)
    parser.add_argument("--glb-out", required=True)
    parser.add_argument("--render-out", required=True)
    return parser.parse_args(argv)


def create_packed_checker_texture(name: str, size: int = 128):
    img = bpy.data.images.new(name=name, width=size, height=size, alpha=False)
    pixels = []
    tile = 16
    for y in range(size):
        for x in range(size):
            even = ((x // tile) + (y // tile)) % 2 == 0
            if even:
                pixels.extend([0.16, 0.42, 0.58, 1.0])
            else:
                pixels.extend([0.82, 0.64, 0.24, 1.0])
    img.pixels = pixels
    img.pack()
    return img


def make_textured_pbr_material(name: str, image):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")

    tex_node = nodes.new(type="ShaderNodeTexImage")
    tex_node.image = image
    tex_node.location = (-320, 200)

    bsdf.inputs["Roughness"].default_value = 0.42
    bsdf.inputs["Metallic"].default_value = 0.15
    links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def make_emissive_metal_material(name: str):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.12, 0.16, 0.22, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.85
    bsdf.inputs["Roughness"].default_value = 0.25
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (0.15, 0.9, 0.7, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 1.8
    return mat


def build_procedural_kiosk_with_bmesh(mat_body, mat_trim):
    # Procedural stepped pavilion base via bmesh + UV map
    mesh = bpy.data.meshes.new("CivicPavilionMesh")
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    bmesh.ops.create_cube(bm, size=2.0)
    for v in bm.verts:
        v.co.z += 1.0
        if v.co.z > 1.5:
            v.co.x *= 0.75
            v.co.y *= 0.75

    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.08, segments=2, affect="EDGES")

    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            loop[uv_layer].uv = (co.x * 0.5 + 0.5, co.y * 0.5 + co.z * 0.25)

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("CivicPavilion", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_body)

    # Procedural road/plaza slab
    bpy.ops.mesh.primitive_plane_add(size=8.0, location=(0.0, 0.0, 0.0))
    plaza = bpy.context.active_object
    plaza.name = "PlazaGround"
    plaza.data.materials.append(mat_trim)

    # Procedural roof fin
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.55, depth=0.35, location=(0.0, 0.0, 2.2))
    cap = bpy.context.active_object
    cap.name = "SensorCap"
    cap.data.materials.append(mat_trim)


def setup_lighting_and_camera():
    world = bpy.data.worlds.new("StudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.08, 0.11, 0.16, 1.0)
        bg.inputs["Strength"].default_value = 0.8

    sun_data = bpy.data.lights.new("KeySun", type="SUN")
    sun_data.energy = 3.5
    sun = bpy.data.objects.new("KeySun", sun_data)
    sun.location = (6.0, -5.0, 9.0)
    sun.rotation_euler = (math.radians(48), math.radians(10), math.radians(38))
    bpy.context.collection.objects.link(sun)

    area_data = bpy.data.lights.new("FillArea", type="AREA")
    area_data.energy = 120.0
    area_data.size = 3.0
    area_data.color = (0.65, 0.85, 1.0)
    area = bpy.data.objects.new("FillArea", area_data)
    area.location = (-4.0, -3.5, 4.0)
    area.rotation_euler = (math.radians(58), 0.0, math.radians(-45))
    bpy.context.collection.objects.link(area)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    cam.location = (5.2, -5.2, 3.6)
    cam.rotation_euler = (math.radians(65), 0.0, math.radians(45))
    bpy.context.collection.objects.link(cam)
    bpy.context.scene.camera = cam


def render_preview(render_out: Path):
    scene = bpy.context.scene
    # Use available Blender 4.5 engine (BLENDER_EEVEE_NEXT or CYCLES)
    engines = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "CYCLES"
    scene.render.resolution_x = 320
    scene.render.resolution_y = 240
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(render_out)
    bpy.ops.render.render(write_still=True)


def main():
    args = parse_args()
    blend_out = Path(args.blend_out)
    glb_out = Path(args.glb_out)
    render_out = Path(args.render_out)
    for p in (blend_out, glb_out, render_out):
        p.parent.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    tex = create_packed_checker_texture("NammaNagar_TileTex", size=128)
    mat_body = make_textured_pbr_material("Pavilion_TexturedPBR", tex)
    mat_trim = make_emissive_metal_material("Sensor_TrimMetal")

    build_procedural_kiosk_with_bmesh(mat_body, mat_trim)
    setup_lighting_and_camera()

    bpy.ops.wm.save_as_mainfile(filepath=str(blend_out))
    render_preview(render_out)
    bpy.ops.export_scene.gltf(
        filepath=str(glb_out),
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_lights=True,
        export_cameras=True,
        export_yup=True,
    )

    stats = {
        "blend": str(blend_out),
        "glb": str(glb_out),
        "render_png": str(render_out),
        "render_bytes": render_out.stat().st_size,
        "glb_bytes": glb_out.stat().st_size,
        "engine": bpy.context.scene.render.engine,
    }
    print("CHATGPT_BLENDER_TEST_OK:", json.dumps(stats))


if __name__ == "__main__":
    main()
