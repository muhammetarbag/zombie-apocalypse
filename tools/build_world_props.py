"""Generate 10 textured Hideout & apocalyptic street .glb models + preview_world_props.png
for Blender 5.3.0.

All models are exported with Y-up (glTF 2.0 binary) and grounded at Y = 0 (Z = 0 in Blender).
Weathered textures (tex_wood_steel.jpg, tex_bunker_wall.jpg, tex_building_ruins.jpg,
tex_asphalt.jpg) are embedded directly into each .glb via Principled BSDF materials
with box/cube UV projection, roughness variation, and bump mapping.
"""

from __future__ import annotations

import math
import os
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

ROOT_DIR = Path(__file__).resolve().parent.parent
MODELS_DIR = ROOT_DIR / "assets" / "models"
PREVIEW_PATH = ROOT_DIR / "preview_world_props.png"

TEXTURE_FILES = {
    "wood_steel": ROOT_DIR / "tex_wood_steel.jpg",
    "bunker_wall": ROOT_DIR / "tex_bunker_wall.jpg",
    "building_ruins": ROOT_DIR / "tex_building_ruins.jpg",
    "asphalt": ROOT_DIR / "tex_asphalt.jpg",
}

_IMAGES: dict[str, bpy.types.Image] = {}
_MATERIALS: dict[str, bpy.types.Material] = {}


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _IMAGES.clear()
    _MATERIALS.clear()


def load_textures() -> None:
    for key, path in TEXTURE_FILES.items():
        if not path.exists():
            raise FileNotFoundError(f"Missing required texture: {path}")
        img = bpy.data.images.load(str(path), check_existing=True)
        try:
            img.pack()
        except RuntimeError:
            pass
        _IMAGES[key] = img


def make_tex_mat(
    name: str,
    tex_key: str,
    tint: tuple[float, float, float] = (1.0, 1.0, 1.0),
    tint_factor: float = 0.55,
    metallic: float = 0.15,
    rough_min: float = 0.55,
    rough_max: float = 0.92,
    bump_strength: float = 0.30,
    uv_scale: float = 1.0,
    emission_color: tuple[float, float, float] | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    if name in _MATERIALS:
        return _MATERIALS[name]

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (620, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (280, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-720, 0)

    mapping = nodes.new("ShaderNodeMapping")
    mapping.location = (-520, 0)
    mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    tex = nodes.new("ShaderNodeTexImage")
    tex.location = (-280, 140)
    tex.image = _IMAGES[tex_key]
    links.new(mapping.outputs["Vector"], tex.inputs["Vector"])

    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.location = (-20, 200)
    mix.inputs["Factor"].default_value = tint_factor
    mix.inputs[7].default_value = (tint[0], tint[1], tint[2], 1.0)
    links.new(tex.outputs["Color"], mix.inputs[6])
    links.new(mix.outputs[2], bsdf.inputs["Base Color"])

    map_r = nodes.new("ShaderNodeMapRange")
    map_r.location = (-20, -40)
    map_r.inputs["From Min"].default_value = 0.0
    map_r.inputs["From Max"].default_value = 1.0
    map_r.inputs["To Min"].default_value = rough_min
    map_r.inputs["To Max"].default_value = rough_max
    links.new(tex.outputs["Color"], map_r.inputs["Value"])
    links.new(map_r.outputs["Result"], bsdf.inputs["Roughness"])

    bump = nodes.new("ShaderNodeBump")
    bump.location = (20, -260)
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.025
    links.new(tex.outputs["Color"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_color is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (
            emission_color[0],
            emission_color[1],
            emission_color[2],
            1.0,
        )
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    _MATERIALS[name] = mat
    return mat


def make_emissive_mat(
    name: str,
    tex_key: str,
    base_color: tuple[float, float, float],
    emission_color: tuple[float, float, float],
    emission_strength: float,
    roughness: float = 0.35,
) -> bpy.types.Material:
    return make_tex_mat(
        name=name,
        tex_key=tex_key,
        tint=base_color,
        tint_factor=0.85,
        metallic=0.05,
        rough_min=roughness,
        rough_max=min(1.0, roughness + 0.15),
        bump_strength=0.12,
        emission_color=emission_color,
        emission_strength=emission_strength,
    )


def box_project_uvs(obj: bpy.types.Object, scale: float = 0.65) -> None:
    """Assign deterministic box/cube UV coordinates based on face normals."""
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()

    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)

    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def create_mesh_object(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, uv_scale: float = 0.65) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    box_project_uvs(obj, scale=uv_scale)
    return obj


def add_box(
    bm: bmesh.types.BMesh,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> list[bmesh.types.BMVert]:
    mat = (
        Matrix.Translation(center)
        @ Euler(rot, "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    return ret["verts"]


def add_cyl(
    bm: bmesh.types.BMesh,
    center: tuple[float, float, float],
    radius: float,
    depth: float,
    segs: int = 16,
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
    radius2: float | None = None,
) -> list[bmesh.types.BMVert]:
    r2 = radius if radius2 is None else radius2
    mat = Matrix.Translation(center) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius,
        radius2=r2,
        depth=depth,
        matrix=mat,
    )
    return ret["verts"]


def add_sphere(
    bm: bmesh.types.BMesh,
    center: tuple[float, float, float],
    radius: float,
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
    subdivisions: int = 2,
) -> list[bmesh.types.BMVert]:
    mat = Matrix.Translation(center) @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius, matrix=mat)
    return ret["verts"]


def join_and_ground(objects: list[bpy.types.Object], name: str) -> bpy.types.Object:
    """Join parts into a single multi-material mesh and ground its min Z at 0.0."""
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = name

    # Ground at Z = 0 and center X/Y around origin
    bbox = [joined.matrix_world @ Vector(corner) for corner in joined.bound_box]
    min_z = min(v.z for v in bbox)
    cx = 0.5 * (min(v.x for v in bbox) + max(v.x for v in bbox))
    cy = 0.5 * (min(v.y for v in bbox) + max(v.y for v in bbox))
    joined.location.x -= cx
    joined.location.y -= cy
    joined.location.z -= min_z
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return joined


def export_glb(obj: bpy.types.Object, filename: str) -> Path:
    MODELS_DIR.mkdir(parents=True, exist_ok=True)
    out_path = MODELS_DIR / filename
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_apply=True,
    )
    return out_path


# ---------------------------------------------------------------------------
# Palette helpers (all backed by the 4 required weathered textures)
# ---------------------------------------------------------------------------

def mat_rv_hull() -> bpy.types.Material:
    return make_tex_mat("RV_Hull", "bunker_wall", tint=(0.76, 0.72, 0.62), tint_factor=0.62, metallic=0.18, rough_min=0.55, rough_max=0.88, bump_strength=0.28)


def mat_rv_stripe() -> bpy.types.Material:
    return make_tex_mat("RV_Stripe", "wood_steel", tint=(0.68, 0.34, 0.16), tint_factor=0.72, metallic=0.22, rough_min=0.58, rough_max=0.90, bump_strength=0.25)


def mat_rust_steel() -> bpy.types.Material:
    return make_tex_mat("Rust_Steel", "wood_steel", tint=(0.56, 0.34, 0.22), tint_factor=0.68, metallic=0.58, rough_min=0.50, rough_max=0.88, bump_strength=0.38)


def mat_dark_steel() -> bpy.types.Material:
    return make_tex_mat("Dark_Steel", "wood_steel", tint=(0.24, 0.26, 0.28), tint_factor=0.75, metallic=0.68, rough_min=0.45, rough_max=0.80, bump_strength=0.30)


def mat_wood() -> bpy.types.Material:
    return make_tex_mat("Weathered_Wood", "wood_steel", tint=(0.62, 0.44, 0.28), tint_factor=0.68, metallic=0.04, rough_min=0.68, rough_max=0.95, bump_strength=0.40)


def mat_charred_wood() -> bpy.types.Material:
    return make_tex_mat("Charred_Wood", "wood_steel", tint=(0.18, 0.14, 0.12), tint_factor=0.82, metallic=0.02, rough_min=0.80, rough_max=0.98, bump_strength=0.45)


def mat_concrete() -> bpy.types.Material:
    return make_tex_mat("Weathered_Concrete", "bunker_wall", tint=(0.62, 0.61, 0.58), tint_factor=0.55, metallic=0.02, rough_min=0.72, rough_max=0.96, bump_strength=0.42)


def mat_ruins_brick() -> bpy.types.Material:
    return make_tex_mat("Ruins_Surface", "building_ruins", tint=(0.65, 0.60, 0.56), tint_factor=0.45, metallic=0.04, rough_min=0.72, rough_max=0.95, bump_strength=0.38)


def mat_rubber() -> bpy.types.Material:
    return make_tex_mat("Tire_Rubber", "asphalt", tint=(0.16, 0.16, 0.17), tint_factor=0.82, metallic=0.04, rough_min=0.75, rough_max=0.95, bump_strength=0.38)


def mat_olive_gear() -> bpy.types.Material:
    return make_tex_mat("Olive_Gear", "bunker_wall", tint=(0.34, 0.42, 0.26), tint_factor=0.74, metallic=0.18, rough_min=0.62, rough_max=0.90, bump_strength=0.30)


def mat_tarp() -> bpy.types.Material:
    return make_tex_mat("Camo_Tarp", "bunker_wall", tint=(0.44, 0.48, 0.34), tint_factor=0.68, metallic=0.02, rough_min=0.75, rough_max=0.95, bump_strength=0.32)


def mat_sandbag() -> bpy.types.Material:
    return make_tex_mat("Sandbag", "bunker_wall", tint=(0.68, 0.58, 0.42), tint_factor=0.70, metallic=0.0, rough_min=0.82, rough_max=0.98, bump_strength=0.35)


def mat_green_metal() -> bpy.types.Material:
    return make_tex_mat("Green_Metal", "wood_steel", tint=(0.24, 0.46, 0.28), tint_factor=0.72, metallic=0.42, rough_min=0.52, rough_max=0.86, bump_strength=0.34)


def mat_police_white() -> bpy.types.Material:
    return make_tex_mat("Police_White", "bunker_wall", tint=(0.74, 0.74, 0.72), tint_factor=0.60, metallic=0.35, rough_min=0.48, rough_max=0.82, bump_strength=0.28)


def mat_police_dark() -> bpy.types.Material:
    return make_tex_mat("Police_Dark", "asphalt", tint=(0.18, 0.20, 0.24), tint_factor=0.76, metallic=0.45, rough_min=0.45, rough_max=0.82, bump_strength=0.28)


def mat_orange_cone() -> bpy.types.Material:
    return make_tex_mat("Orange_Cone", "bunker_wall", tint=(0.88, 0.34, 0.08), tint_factor=0.80, metallic=0.05, rough_min=0.52, rough_max=0.78, bump_strength=0.20)


def mat_solar_blue() -> bpy.types.Material:
    return make_tex_mat("Solar_Cell", "asphalt", tint=(0.14, 0.24, 0.48), tint_factor=0.78, metallic=0.55, rough_min=0.20, rough_max=0.42, bump_strength=0.15)


def mat_broken_glass() -> bpy.types.Material:
    return make_tex_mat("Broken_Glass", "bunker_wall", tint=(0.45, 0.58, 0.62), tint_factor=0.72, metallic=0.25, rough_min=0.15, rough_max=0.38, bump_strength=0.25)


def mat_bark() -> bpy.types.Material:
    return make_tex_mat("Dead_Bark", "wood_steel", tint=(0.34, 0.27, 0.22), tint_factor=0.72, metallic=0.0, rough_min=0.82, rough_max=0.98, bump_strength=0.50)


def mat_amber_glow() -> bpy.types.Material:
    return make_emissive_mat("Amber_Glow", "bunker_wall", (1.0, 0.68, 0.25), (1.0, 0.58, 0.16), 2.4, roughness=0.25)


def mat_ember_glow() -> bpy.types.Material:
    return make_emissive_mat("Ember_Glow", "asphalt", (1.0, 0.35, 0.06), (1.0, 0.32, 0.04), 4.0, roughness=0.55)


def mat_lamp_yellow() -> bpy.types.Material:
    return make_emissive_mat("Lamp_Yellow", "bunker_wall", (1.0, 0.85, 0.35), (1.0, 0.82, 0.32), 2.8, roughness=0.25)


def mat_hazard_orange() -> bpy.types.Material:
    return make_emissive_mat("Hazard_Orange", "bunker_wall", (1.0, 0.45, 0.08), (1.0, 0.42, 0.05), 2.2, roughness=0.30)


# ---------------------------------------------------------------------------
# 10 Detailed Prop Builders
# ---------------------------------------------------------------------------

def build_caravan() -> bpy.types.Object:
    parts: list[bpy.types.Object] = []

    # Main RV body + cab nose
    bm_hull = bmesh.new()
    add_box(bm_hull, (0.0, 0.0, 1.35), (4.2, 2.05, 1.95))
    add_box(bm_hull, (2.35, 0.0, 1.15), (0.95, 1.92, 1.45))  # nose cab
    add_box(bm_hull, (2.78, 0.0, 0.68), (0.35, 1.96, 0.45))  # front bumper block
    add_box(bm_hull, (0.0, 0.0, 2.38), (4.05, 1.92, 0.12))   # roof cap
    parts.append(create_mesh_object("Caravan_Hull", bm_hull, mat_rv_hull()))

    # Side weathered stripe & door frame
    bm_stripe = bmesh.new()
    add_box(bm_stripe, (-0.1, 1.04, 1.05), (3.8, 0.04, 0.24))
    add_box(bm_stripe, (-0.1, -1.04, 1.05), (3.8, 0.04, 0.24))
    add_box(bm_stripe, (-0.85, -1.04, 1.25), (0.85, 0.05, 1.55))  # side door
    parts.append(create_mesh_object("Caravan_Stripe", bm_stripe, mat_rv_stripe()))

    # Glowing amber windows
    bm_win = bmesh.new()
    for wx in (-1.35, 0.15, 1.15):
        add_box(bm_win, (wx, 1.04, 1.58), (0.78, 0.05, 0.56))
    for wx in (0.25, 1.25):
        add_box(bm_win, (wx, -1.04, 1.58), (0.74, 0.05, 0.52))
    add_box(bm_win, (2.18, 0.0, 1.52), (0.12, 1.56, 0.54), rot=(0.0, 0.22, 0.0))  # windshield
    parts.append(create_mesh_object("Caravan_Windows", bm_win, mat_amber_glow()))

    # Rusted roof rack, rear ladder, AC unit, chassis rails
    bm_rust = bmesh.new()
    add_box(bm_rust, (0.0, 0.0, 0.42), (4.6, 1.55, 0.18))  # chassis
    # Roof rack rails
    for ry in (-0.78, 0.78):
        add_box(bm_rust, (-0.35, ry, 2.54), (2.6, 0.06, 0.06))
    for rx in (-1.5, -0.8, -0.1, 0.6, 0.9):
        add_box(bm_rust, (rx, 0.0, 2.54), (0.06, 1.62, 0.06))
    # AC unit on roof
    add_box(bm_rust, (1.35, 0.0, 2.56), (0.82, 0.78, 0.28))
    # Rear ladder
    for ly in (-0.28, 0.28):
        add_box(bm_rust, (-2.16, ly, 1.48), (0.06, 0.06, 1.95))
    for lz in (0.65, 1.0, 1.35, 1.7, 2.05, 2.38):
        add_box(bm_rust, (-2.16, 0.0, lz), (0.05, 0.56, 0.05))
    # Awning arms
    for ay in (-1.05,):
        add_box(bm_rust, (0.35, ay - 0.55, 1.92), (0.05, 1.15, 0.05), rot=(0.35, 0.0, 0.0))
        add_box(bm_rust, (1.65, ay - 0.55, 1.92), (0.05, 1.15, 0.05), rot=(0.35, 0.0, 0.0))
    parts.append(create_mesh_object("Caravan_Rust", bm_rust, mat_rust_steel()))

    # Awning canopy (tente)
    bm_tarp = bmesh.new()
    add_box(bm_tarp, (0.85, -1.62, 1.98), (2.25, 1.25, 0.05), rot=(0.34, 0.0, 0.0))
    parts.append(create_mesh_object("Caravan_Awning", bm_tarp, mat_tarp()))

    # 4 main wheels + 1 rear spare tire
    bm_tire = bmesh.new()
    for wx in (-1.25, 1.85):
        for wy in (-0.98, 0.98):
            add_cyl(bm_tire, (wx, wy, 0.36), 0.36, 0.24, segs=18, rot=(math.pi / 2, 0.0, 0.0))
    add_cyl(bm_tire, (-2.24, 0.52, 1.12), 0.34, 0.22, segs=18, rot=(0.0, math.pi / 2, 0.0))
    parts.append(create_mesh_object("Caravan_Tires", bm_tire, mat_rubber()))

    return join_and_ground(parts, "caravan")


def build_watchtower() -> bpy.types.Object:
    parts: list[bpy.types.Object] = []

    # Wooden posts, cross-bracing, deck platform, ladder
    bm_wood = bmesh.new()
    for px in (-0.95, 0.95):
        for py in (-0.95, 0.95):
            add_box(bm_wood, (px, py, 1.85), (0.16, 0.16, 3.7))
    # Platform deck at z=2.35
    add_box(bm_wood, (0.0, 0.0, 2.35), (2.25, 2.25, 0.14))
    # Cross braces
    for side_y in (-0.95, 0.95):
        add_box(bm_wood, (0.0, side_y, 1.25), (2.35, 0.08, 0.10), rot=(0.0, 0.65, 0.0))
        add_box(bm_wood, (0.0, side_y, 1.25), (2.35, 0.08, 0.10), rot=(0.0, -0.65, 0.0))
    # Wooden railing
    for ry in (-1.02, 1.02):
        add_box(bm_wood, (0.0, ry, 3.05), (2.15, 0.08, 0.08))
    add_box(bm_wood, (-1.02, 0.0, 3.05), (0.08, 2.15, 0.08))
    add_box(bm_wood, (1.02, 0.0, 3.05), (0.08, 2.15, 0.08))
    # Ladder on -X side
    for ly in (-0.28, 0.28):
        add_box(bm_wood, (-1.28, ly, 1.25), (0.07, 0.07, 2.55), rot=(0.0, 0.22, 0.0))
    for i in range(7):
        lz = 0.30 + i * 0.34
        lx = -1.52 + i * 0.075
        add_box(bm_wood, (lx, 0.0, lz), (0.05, 0.56, 0.05))
    parts.append(create_mesh_object("Watchtower_Wood", bm_wood, mat_wood()))

    # Sandbag parapet around platform
    bm_sb = bmesh.new()
    for sx in (-0.65, 0.0, 0.65):
        add_box(bm_sb, (sx, 0.96, 2.54), (0.58, 0.26, 0.22))
        add_box(bm_sb, (sx, -0.96, 2.54), (0.58, 0.26, 0.22))
        add_box(bm_sb, (sx, 0.96, 2.75), (0.52, 0.24, 0.20))
    for sy in (-0.55, 0.0, 0.55):
        add_box(bm_sb, (0.96, sy, 2.54), (0.26, 0.52, 0.22))
        add_box(bm_sb, (0.96, sy, 2.75), (0.24, 0.48, 0.20))
    parts.append(create_mesh_object("Watchtower_Sandbags", bm_sb, mat_sandbag()))

    # Corrugated tin roof + steel searchlight housing
    bm_tin = bmesh.new()
    add_box(bm_tin, (0.0, 0.0, 3.72), (2.45, 2.45, 0.08), rot=(0.0, 0.10, 0.0))
    for r in range(-5, 6):
        add_box(bm_tin, (0.0, r * 0.22, 3.77), (2.42, 0.08, 0.05), rot=(0.0, 0.10, 0.0))
    # Searchlight housing
    add_cyl(bm_tin, (0.95, 0.65, 3.15), 0.18, 0.30, segs=14, rot=(0.0, math.pi / 2 + 0.25, 0.0))
    add_box(bm_tin, (0.95, 0.65, 2.95), (0.10, 0.10, 0.26))
    parts.append(create_mesh_object("Watchtower_Roof", bm_tin, mat_rust_steel()))

    # Searchlight glowing lens
    bm_lens = bmesh.new()
    add_cyl(bm_lens, (1.10, 0.65, 3.11), 0.15, 0.05, segs=14, rot=(0.0, math.pi / 2 + 0.25, 0.0))
    parts.append(create_mesh_object("Watchtower_Lens", bm_lens, mat_lamp_yellow()))

    return join_and_ground(parts, "watchtower")


def build_camp_tent_gear() -> bpy.types.Object:
    parts: list[bpy.types.Object] = []

    # Tarp lean-to shelter
    bm_tarp = bmesh.new()
    add_box(bm_tarp, (0.0, 0.0, 1.18), (2.3, 1.95, 0.05), rot=(0.36, 0.0, 0.0))
    add_box(bm_tarp, (0.0, -0.88, 0.72), (2.25, 0.05, 1.38))  # back flap
    parts.append(create_mesh_object("Camp_Tarp", bm_tarp, mat_tarp()))

    # Tent poles + weapon rack + wood crate
    bm_wood = bmesh.new()
    for px in (-1.05, 1.05):
        add_cyl(bm_wood, (px, 0.85, 0.75), 0.04, 1.5, segs=10)
        add_cyl(bm_wood, (px, -0.85, 0.45), 0.04, 0.9, segs=10)
    # Weapon rack frame
    add_box(bm_wood, (-0.55, 0.15, 0.55), (0.85, 0.35, 0.08))
    add_box(bm_wood, (-0.92, 0.15, 0.60), (0.08, 0.32, 1.15))
    add_box(bm_wood, (-0.18, 0.15, 0.60), (0.08, 0.32, 1.15))
    add_box(bm_wood, (-0.55, 0.15, 1.02), (0.82, 0.10, 0.08))
    # Supply crate under tarp
    add_box(bm_wood, (0.45, -0.15, 0.26), (0.72, 0.52, 0.48))
    parts.append(create_mesh_object("Camp_Wood", bm_wood, mat_wood()))

    # Rifles leaning on weapon rack + battery box
    bm_steel = bmesh.new()
    for rx in (-0.75, -0.55, -0.35):
        add_box(bm_steel, (rx, 0.22, 0.64), (0.06, 0.12, 0.92), rot=(0.18, 0.0, 0.0))
    # Battery box next to solar panel
    add_box(bm_steel, (1.45, -0.35, 0.22), (0.42, 0.32, 0.36))
    parts.append(create_mesh_object("Camp_Steel", bm_steel, mat_dark_steel()))

    # Rainwater collector barrel + stand
    bm_barrel = bmesh.new()
    add_cyl(bm_barrel, (-1.48, -0.45, 0.56), 0.34, 0.96, segs=18)
    parts.append(create_mesh_object("Camp_WaterBarrel", bm_barrel, mat_green_metal()))

    # Solar panel tilted frame
    bm_solar = bmesh.new()
    add_box(bm_solar, (1.45, 0.35, 0.68), (0.95, 0.68, 0.05), rot=(0.55, 0.0, 0.0))
    parts.append(create_mesh_object("Camp_Solar", bm_solar, mat_solar_blue()))

    # Stacked tire barrier
    bm_tires = bmesh.new()
    for tx, ty, tz in [
        (0.55, 1.15, 0.16),
        (1.22, 1.12, 0.16),
        (0.88, 1.14, 0.46),
        (-0.15, 1.18, 0.16),
    ]:
        add_cyl(bm_tires, (tx, ty, tz), 0.34, 0.26, segs=16)
    parts.append(create_mesh_object("Camp_Tires", bm_tires, mat_rubber()))

    return join_and_ground(parts, "camp_tent_gear")


def build_fire_barrel() -> bpy.types.Object:
    parts: list[bpy.types.Object] = []

    # Rusty ribbed steel barrel
    bm_drum = bmesh.new()
    add_cyl(bm_drum, (0.0, 0.0, 0.48), 0.34, 0.96, segs=20)
    for rz in (0.18, 0.48, 0.78, 0.94):
        add_cyl(bm_drum, (0.0, 0.0, rz), 0.36, 0.04, segs=20)
    parts.append(create_mesh_object("FireBarrel_Drum", bm_drum, mat_rust_steel()))

    # Burnt charred logs sticking out of top
    bm_logs = bmesh.new()
    add_cyl(bm_logs, (-0.08, 0.06, 0.96), 0.065, 0.52, segs=10, rot=(0.35, 0.42, 0.2))
    add_cyl(bm_logs, (0.10, -0.05, 0.94), 0.06, 0.48, segs=10, rot=(-0.38, -0.32, 0.5))
    add_cyl(bm_logs, (0.02, 0.02, 0.92), 0.055, 0.45, segs=10, rot=(0.22, -0.45, -0.4))
    parts.append(create_mesh_object("FireBarrel_Logs", bm_logs, mat_charred_wood()))

    # Warm orange glowing embers
    bm_ember = bmesh.new()
    add_sphere(bm_ember, (0.0, 0.0, 0.88), 0.24, scale=(1.0, 1.0, 0.45), subdivisions=2)
    add_sphere(bm_ember, (0.06, -0.05, 0.94), 0.11, scale=(1.0, 1.0, 0.7), subdivisions=1)
    parts.append(create_mesh_object("FireBarrel_Embers", bm_ember, mat_ember_glow()))

    return join_and_ground(parts, "fire_barrel")


def build_workbench() -> bpy.types.Object:
    parts: list[bpy.types.Object] = []

    # Heavy wooden workbench table + legs + shelf
    bm_wood = bmesh.new()
    add_box(bm_wood, (0.0, 0.0, 0.86), (1.95, 0.86, 0.09))  # tabletop
    add_box(bm_wood, (0.0, 0.0, 0.28), (1.78, 0.72, 0.06))  # lower shelf
    for lx in (-0.86, 0.86):
        for ly in (-0.34, 0.34):
            add_box(bm_wood, (lx, ly, 0.43), (0.10, 0.10, 0.86))
    parts.append(create_mesh_object("Bench_Wood", bm_wood, mat_wood()))

    # Military radio + antenna + vise + rifle on bench
    bm_steel = bmesh.new()
    add_box(bm_steel, (-0.52, -0.14, 1.08), (0.44, 0.30, 0.34))  # radio body
    add_cyl(bm_steel, (-0.68, -0.22, 1.62), 0.018, 0.85, segs=8)  # antenna
    add_box(bm_steel, (0.15, 0.05, 0.96), (0.78, 0.12, 0.10))     # rifle on bench
    add_box(bm_steel, (0.76, 0.28, 0.98), (0.18, 0.20, 0.18))     # bench vise
    # Work lamp arm & shade
    add_cyl(bm_steel, (0.78, -0.26, 1.18), 0.022, 0.56, segs=8)
    add_cyl(bm_steel, (0.68, -0.22, 1.44), 0.12, 0.14, segs=12, radius2=0.04, rot=(0.4, -0.4, 0.0))
    parts.append(create_mesh_object("Bench_Radio_Tools", bm_steel, mat_dark_steel()))

    # Portable generator beside bench
    bm_gen = bmesh.new()
    add_box(bm_gen, (1.35, 0.0, 0.34), (0.62, 0.46, 0.52))
    add_box(bm_gen, (1.35, 0.0, 0.62), (0.66, 0.50, 0.06))
    parts.append(create_mesh_object("Bench_Generator", bm_gen, mat_rust_steel()))

    # Green ammo crates (stacked under & beside bench)
    bm_ammo = bmesh.new()
    add_box(bm_ammo, (-0.42, 0.02, 0.46), (0.52, 0.34, 0.28))
    add_box(bm_ammo, (-0.42, 0.02, 0.72), (0.48, 0.30, 0.22))
    add_box(bm_ammo, (0.38, 0.0, 0.45), (0.58, 0.38, 0.26))
    parts.append(create_mesh_object("Bench_AmmoCrates", bm_ammo, mat_olive_gear()))

    # Yellow work lamp bulb
    bm_lamp = bmesh.new()
    add_sphere(bm_lamp, (0.66, -0.20, 1.40), 0.07, subdivisions=1)
    parts.append(create_mesh_object("Bench_LampGlow", bm_lamp, mat_lamp_yellow()))

    return join_and_ground(parts, "workbench")


def build_wrecked_car() -> bpy.types.Object:
    parts: list[bpy.types.Object] = []

    # Police sedan lower chassis (dark) + hood/trunk
    bm_dark = bmesh.new()
    add_box(bm_dark, (0.0, 0.0, 0.52), (4.25, 1.76, 0.58))
    # Smashed crumpled hood tilted slightly
    add_box(bm_dark, (1.52, 0.0, 0.78), (1.15, 1.66, 0.14), rot=(0.08, 0.14, 0.0))
    add_box(bm_dark, (2.15, 0.0, 0.34), (0.24, 1.78, 0.24))  # front bumper
    add_box(bm_dark, (-2.12, 0.0, 0.36), (0.24, 1.78, 0.26)) # rear bumper
    parts.append(create_mesh_object("WreckCar_Dark", bm_dark, mat_police_dark()))

    # Police white doors + cabin roof
    bm_white = bmesh.new()
    add_box(bm_white, (-0.15, 0.0, 1.10), (1.95, 1.56, 0.58))  # cabin
    add_box(bm_white, (-0.15, 0.88, 0.56), (1.72, 0.06, 0.54))  # right door
    # Tilted open left door
    add_box(bm_white, (0.15, -1.18, 0.58), (1.12, 0.08, 0.56), rot=(0.12, 0.0, -0.68))
    # Roof lightbar base
    add_box(bm_white, (-0.10, 0.0, 1.44), (0.34, 1.15, 0.10))
    parts.append(create_mesh_object("WreckCar_White", bm_white, mat_police_white()))

    # Broken/cracked windshield & side glass
    bm_glass = bmesh.new()
    add_box(bm_glass, (0.76, 0.0, 1.08), (0.10, 1.42, 0.48), rot=(0.0, -0.45, 0.0))
    add_box(bm_glass, (-1.04, 0.0, 1.08), (0.10, 1.38, 0.44), rot=(0.0, 0.42, 0.0))
    parts.append(create_mesh_object("WreckCar_Glass", bm_glass, mat_broken_glass()))

    # Flat/deflated tires (squashed Z scale)
    bm_tire = bmesh.new()
    for wx in (-1.28, 1.32):
        for wy in (-0.86, 0.86):
            add_cyl(bm_tire, (wx, wy, 0.26), 0.32, 0.22, segs=16, rot=(math.pi / 2, 0.0, 0.0))
    parts.append(create_mesh_object("WreckCar_Tires", bm_tire, mat_rubber()))

    # Dim orange hazard blinker lights (front & rear corners + roof beacon)
    bm_haz = bmesh.new()
    add_box(bm_haz, (2.12, -0.72, 0.56), (0.10, 0.22, 0.14))
    add_box(bm_haz, (2.12, 0.72, 0.56), (0.10, 0.22, 0.14))
    add_box(bm_haz, (-0.10, -0.35, 1.50), (0.28, 0.34, 0.12))
    parts.append(create_mesh_object("WreckCar_Hazard", bm_haz, mat_hazard_orange()))

    return join_and_ground(parts, "wrecked_car")


def build_street_dumpster() -> bpy.types.Object:
    parts: list[bpy.types.Object] = []

    # Overturned green metal dumpster (tilted on its side)
    bm_dump = bmesh.new()
    add_box(bm_dump, (0.0, 0.0, 0.62), (1.85, 1.15, 1.05), rot=(0.68, 0.08, 0.18))
    add_box(bm_dump, (0.0, 0.55, 0.92), (1.92, 0.08, 1.12), rot=(0.68, 0.08, 0.18))  # top rim
    parts.append(create_mesh_object("Dumpster_Body", bm_dump, mat_green_metal()))

    # Spilled black trash bags
    bm_bags = bmesh.new()
    for bx, by, bz, r in [
        (0.65, -0.75, 0.22, 0.32),
        (0.15, -0.88, 0.20, 0.28),
        (-0.42, -0.80, 0.24, 0.34),
        (0.92, -0.35, 0.18, 0.24),
    ]:
        add_sphere(bm_bags, (bx, by, bz), r, scale=(1.1, 0.95, 0.72), subdivisions=2)
    parts.append(create_mesh_object("Dumpster_TrashBags", bm_bags, mat_rubber()))

    # Broken wooden pallet leaning beside dumpster
    bm_pal = bmesh.new()
    for sx in (-1.28, -0.95, -0.62):
        add_box(bm_pal, (sx, 0.35, 0.36), (0.08, 0.95, 0.06), rot=(0.15, -0.45, 0.25))
    for sy in (0.05, 0.35, 0.65):
        add_box(bm_pal, (-0.95, sy, 0.42), (0.85, 0.10, 0.04), rot=(0.15, -0.45, 0.25))
    parts.append(create_mesh_object("Dumpster_Pallet", bm_pal, mat_wood()))

    return join_and_ground(parts, "street_dumpster")


def build_bus_stop() -> bpy.types.Object:
    parts: list[bpy.types.Object] = []

    # Metal shelter frame, posts, roof, ad box
    bm_frame = bmesh.new()
    for px in (-1.25, 0.0, 1.25):
        add_cyl(bm_frame, (px, -0.62, 1.15), 0.045, 2.30, segs=10)
    add_cyl(bm_frame, (-1.25, 0.55, 1.15), 0.045, 2.30, segs=10)
    add_cyl(bm_frame, (1.25, 0.55, 1.15), 0.045, 2.30, segs=10)
    # Tilted damaged roof
    add_box(bm_frame, (0.0, 0.0, 2.32), (2.85, 1.45, 0.10), rot=(0.06, -0.04, 0.0))
    # Side ad frame
    add_box(bm_frame, (-1.25, -0.02, 1.18), (0.14, 1.05, 1.75))
    parts.append(create_mesh_object("BusStop_Frame", bm_frame, mat_dark_steel()))

    # Cracked/broken back glass panels (one missing)
    bm_glass = bmesh.new()
    add_box(bm_glass, (-0.62, -0.62, 1.22), (1.12, 0.03, 1.65))
    add_box(bm_glass, (0.62, -0.62, 0.85), (1.05, 0.03, 0.88), rot=(0.0, 0.08, 0.0))  # shattered half-pane
    parts.append(create_mesh_object("BusStop_Glass", bm_glass, mat_broken_glass()))

    # Leaning wooden bench
    bm_bench = bmesh.new()
    add_box(bm_bench, (0.15, -0.22, 0.48), (1.75, 0.44, 0.06), rot=(0.08, -0.09, 0.04))
    add_box(bm_bench, (0.15, -0.42, 0.72), (1.75, 0.06, 0.32), rot=(0.08, -0.09, 0.04))
    for lx in (-0.55, 0.85):
        add_box(bm_bench, (lx, -0.22, 0.24), (0.08, 0.36, 0.46), rot=(0.08, -0.09, 0.04))
    parts.append(create_mesh_object("BusStop_Bench", bm_bench, mat_wood()))

    return join_and_ground(parts, "bus_stop")


def build_street_barriers() -> bpy.types.Object:
    parts: list[bpy.types.Object] = []

    # Concrete Jersey barrier
    bm_conc = bmesh.new()
    add_box(bm_conc, (-0.55, 0.0, 0.16), (2.10, 0.62, 0.32))
    add_box(bm_conc, (-0.55, 0.0, 0.56), (2.06, 0.34, 0.54))
    parts.append(create_mesh_object("Barriers_Concrete", bm_conc, mat_concrete()))

    # Leaning traffic light pole + knocked-over street sign
    bm_pole = bmesh.new()
    add_cyl(bm_pole, (1.15, -0.35, 1.45), 0.065, 2.95, segs=12, rot=(0.14, 0.22, 0.0))
    add_box(bm_pole, (1.55, -0.52, 2.75), (0.34, 0.32, 0.78), rot=(0.14, 0.22, 0.0))
    # Knocked-over street sign lying on ground
    add_cyl(bm_pole, (0.15, 0.78, 0.06), 0.035, 1.65, segs=10, rot=(0.0, math.pi / 2 - 0.05, 0.35))
    add_box(bm_pole, (0.85, 1.02, 0.08), (0.48, 0.48, 0.04), rot=(0.05, 0.08, 0.35))
    parts.append(create_mesh_object("Barriers_Poles", bm_pole, mat_rust_steel()))

    # Orange traffic cones
    bm_cones = bmesh.new()
    for cx, cy, tilt in [(-1.35, 0.65, 0.0), (-0.45, 0.72, 0.0), (0.65, -0.68, 1.25)]:
        rot = (tilt, 0.0, 0.4) if tilt else (0.0, 0.0, 0.0)
        z = 0.22 if tilt else 0.32
        add_box(bm_cones, (cx, cy, 0.03 if not tilt else 0.16), (0.34, 0.34, 0.05), rot=rot)
        add_cyl(bm_cones, (cx, cy, z), 0.14, 0.58, segs=12, radius2=0.03, rot=rot)
    parts.append(create_mesh_object("Barriers_Cones", bm_cones, mat_orange_cone()))

    return join_and_ground(parts, "street_barriers")


def build_dead_tree() -> bpy.types.Object:
    parts: list[bpy.types.Object] = []

    # Concrete planter curb
    bm_curb = bmesh.new()
    add_box(bm_curb, (0.0, 0.0, 0.16), (1.35, 1.35, 0.32))
    add_box(bm_curb, (0.0, 0.0, 0.14), (1.05, 1.05, 0.26))
    parts.append(create_mesh_object("Tree_Planter", bm_curb, mat_concrete()))

    # Gnarled leafless trunk + twisted branches
    bm_tree = bmesh.new()
    add_cyl(bm_tree, (0.0, 0.0, 0.88), 0.22, 1.35, segs=12, radius2=0.14, rot=(0.06, -0.08, 0.0))
    add_cyl(bm_tree, (-0.06, 0.05, 1.85), 0.14, 1.05, segs=10, radius2=0.08, rot=(-0.12, 0.18, 0.2))
    # Main branches
    branches = [
        ((0.28, 0.12, 2.25), 0.075, 1.15, (0.35, 0.65, 0.3)),
        ((-0.34, -0.10, 2.15), 0.070, 1.10, (-0.42, -0.62, -0.2)),
        ((0.05, -0.32, 2.45), 0.055, 0.95, (-0.68, 0.22, 0.5)),
        ((-0.18, 0.36, 2.38), 0.055, 0.92, (0.65, -0.25, -0.4)),
        ((0.62, 0.28, 2.78), 0.035, 0.68, (0.25, 0.85, 0.6)),
        ((-0.65, -0.24, 2.65), 0.035, 0.65, (-0.30, -0.82, -0.5)),
    ]
    for pos, rad, length, rot in branches:
        add_cyl(bm_tree, pos, rad, length, segs=8, radius2=rad * 0.4, rot=rot)
    parts.append(create_mesh_object("Tree_Bark", bm_tree, mat_bark()))

    return join_and_ground(parts, "dead_tree")


# ---------------------------------------------------------------------------
# Preview Render (bright 2x5 showcase of all 10 models)
# ---------------------------------------------------------------------------

def render_preview(models: list[bpy.types.Object]) -> None:
    # Arrange in 2 rows x 5 columns for a clear bright showcase
    positions = [
        (-8.5, 2.8), (-4.2, 2.8), (0.0, 2.8), (4.2, 2.8), (8.5, 2.8),
        (-8.5, -3.2), (-4.2, -3.2), (0.0, -3.2), (4.2, -3.2), (8.5, -3.2),
    ]
    for obj, (px, py) in zip(models, positions):
        obj.location = (px, py, 0.0)
        obj.rotation_euler = (0.0, 0.0, -0.45)

    # Bright studio ground plane
    bm_g = bmesh.new()
    add_box(bm_g, (0.0, 0.0, -0.05), (26.0, 14.0, 0.10))
    create_mesh_object("Preview_Ground", bm_g, make_tex_mat("Preview_Floor", "asphalt", tint=(0.45, 0.45, 0.47), tint_factor=0.65, metallic=0.0, rough_min=0.82, rough_max=0.95, bump_strength=0.2))

    # World bright ambient light
    world = bpy.data.worlds.new("PreviewWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.62, 0.66, 0.72, 1.0)
        bg.inputs["Strength"].default_value = 1.4

    # Sun + fill lights
    sun_data = bpy.data.lights.new("KeySun", type="SUN")
    sun_data.energy = 3.2
    sun_obj = bpy.data.objects.new("KeySun", sun_data)
    sun_obj.rotation_euler = (0.65, 0.25, 0.75)
    bpy.context.scene.collection.objects.link(sun_obj)

    fill_data = bpy.data.lights.new("FillArea", type="AREA")
    fill_data.energy = 1200.0
    fill_data.size = 14.0
    fill_obj = bpy.data.objects.new("FillArea", fill_data)
    fill_obj.location = (0.0, -10.0, 9.0)
    fill_obj.rotation_euler = (0.75, 0.0, 0.0)
    bpy.context.scene.collection.objects.link(fill_obj)

    # Camera framing all 10 props with clean margins
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 32.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    cam_obj.location = (0.0, -22.5, 11.8)
    direction = Vector((0.0, -0.3, 1.0)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 1080
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(PREVIEW_PATH)
    bpy.ops.render.render(write_still=True)


def main() -> None:
    reset_scene()
    load_textures()

    builders = [
        ("caravan.glb", build_caravan),
        ("watchtower.glb", build_watchtower),
        ("camp_tent_gear.glb", build_camp_tent_gear),
        ("fire_barrel.glb", build_fire_barrel),
        ("workbench.glb", build_workbench),
        ("wrecked_car.glb", build_wrecked_car),
        ("street_dumpster.glb", build_street_dumpster),
        ("bus_stop.glb", build_bus_stop),
        ("street_barriers.glb", build_street_barriers),
        ("dead_tree.glb", build_dead_tree),
    ]

    built_objects: list[bpy.types.Object] = []
    for filename, builder in builders:
        obj = builder()
        out_path = export_glb(obj, filename)
        size_kb = out_path.stat().st_size / 1024.0
        print(f"Exported {out_path.name}: {size_kb:.1f} KB")
        built_objects.append(obj)

    render_preview(built_objects)
    print(f"Rendered preview: {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
