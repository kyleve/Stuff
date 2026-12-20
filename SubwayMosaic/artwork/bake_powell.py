"""Rebuild the original track-wall lighting asset using Blender 4.5.3 Cycles in background mode."""

from math import pi
from pathlib import Path

import bpy

if not bpy.app.background:
    raise RuntimeError("Bake the light map in a separate background process.")

output = Path("powell-light.webp").resolve()
if output.exists():
    raise FileExistsError(output)

# Use the Three.js coordinates directly. An orthographic camera looks down
# -Z, projecting each pixel onto a white Lambertian receiver. Hide blockers
# from primary rays only so the light map records their shadows and bounce.
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 64
scene.cycles.max_bounces = 5
scene.cycles.diffuse_bounces = 4
scene.cycles.use_denoising = True
scene.render.resolution_x = 1280
scene.render.resolution_y = 256
scene.render.resolution_percentage = 100
scene.render.threads_mode = "FIXED"
scene.render.threads = 5
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "WEBP"
scene.render.image_settings.quality = 95
scene.render.image_settings.color_mode = "RGB"
scene.render.filepath = str(output)
scene.world = bpy.data.worlds.new("Ambient fill")
scene.world.color = (0.023, 0.022, 0.021)


def diffuse(rgb):
    mat = bpy.data.materials.new("Paint")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    matte = nodes.new("ShaderNodeBsdfDiffuse")
    matte.inputs["Color"].default_value = (*rgb, 1)
    mat.node_tree.links.new(
        matte.outputs[0], nodes["Material Output"].inputs["Surface"]
    )
    return mat


def box(mat, dimensions, center):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    obj = bpy.context.object
    obj.dimensions = dimensions
    obj.data.materials.append(mat)
    obj.visible_camera = False
    return obj


def area(x, y, z, width, height, color, power):
    data = bpy.data.lights.new("Fixture", "AREA")
    data.shape = "RECTANGLE"
    data.size, data.size_y = width, height
    data.color = color
    data.energy = power
    lamp = bpy.data.objects.new("Fixture", data)
    lamp.location = (x, y, z)
    scene.collection.objects.link(lamp)


bpy.ops.object.camera_add(location=(10, -2.5, 4))
scene.camera = bpy.context.object
scene.camera.data.type = "ORTHO"
scene.camera.data.ortho_scale = 40
bpy.ops.mesh.primitive_plane_add(size=1, location=(10, -2.5, -9.5))
wall = bpy.context.object
wall.dimensions = (48, 8.1, 0)
wall.data.materials.append(diffuse((1, 1, 1)))
black = diffuse((0.025, 0.017, 0.014))
beam = diffuse((0.52, 0.38, 0.26))
slat = diffuse((0.17, 0.085, 0.041))
steel = diffuse((0.28, 0.24, 0.19))
box(black, (62, 0.25, 6.8), (10, 1.83, -6.3))
for i in range(-80, 176):
    box(slat, (0.166, 0.18, 6.65), (i * 0.209, 1.59, -6.23))
box(black, (62, 0.22, 7), (10, -6.57, -6.15))
box(diffuse((0.28, 0.11, 0.063)), (62, 0.38, 15), (10, -5.71, 4.62))
box(beam, (62, 0.3, 22.5), (10, 2.15, 8.25))
box(beam, (62, 0.68, 1.68), (10, 1.68, -2.19))
for i in range(-2, 5):
    box(beam, (0.72, 0.69, 22), (-4.5 + i * 9, 1.66, 8))
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=24,
        radius=0.49,
        depth=6.85,
        location=(1.49 + 9 * i, -2.1, -1.94),
        rotation=(pi / 2, 0, 0),
    )
    col = bpy.context.object
    col.visible_camera = False
    col.data.materials.append(steel)
for y in (1.125, -0.063):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=16,
        radius=0.064,
        depth=50,
        location=(10, y, -9.41),
        rotation=(0, pi / 2, 0),
    )
    conduit = bpy.context.object
    conduit.visible_camera = False
    conduit.data.materials.append(black)
    for n in range(-4, 11):
        box(black, (0.085, 0.2, 0.19), (1.5 + 3 * n, y, -9.4))

# Tubes above the tracks and broader lamps along the platform.
warm = (1, 0.50, 0.22)
ivory = (1, 0.85, 0.63)
cool = (0.52, 1, 0.83)
for x, color, watts in [
    (-11, ivory, 55),
    (-3, warm, 56),
    (5, ivory, 58),
    (12, cool, 54),
    (20, ivory, 68),
    (28, warm, 52),
    (36, ivory, 53),
]:
    area(x, 1.20, -6.65, 3.65, 0.23, color, watts)
    area(x + 0.55, 0.40, -0.75, 4.2, 1.34, color, watts * 1.85)

bpy.ops.render.render(write_still=True)
