#!/usr/bin/env python3
"""Generate 4 Hideout .glb props, 6 Weapon .glb models, and preview_models.png using Blender 5.3.0."""

import math
import os
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


def clear_scene() -> None:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for col in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras, bpy.data.lights):
        for item in list(col):
            if item.users == 0:
                col.remove(item)


def make_material(
    name: str,
    base_color: tuple[float, float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.6,
    emission_color: tuple[float, float, float, float] | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = base_color
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission_color is not None and emission_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = emission_color
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def get_palette() -> dict[str, bpy.types.Material]:
    return {
        "caravan_body": make_material("caravan_body", (0.24, 0.25, 0.21, 1.0), metallic=0.25, roughness=0.68),
        "caravan_stripe": make_material("caravan_stripe", (0.36, 0.17, 0.08, 1.0), metallic=0.1, roughness=0.72),
        "dark_metal": make_material("dark_metal", (0.08, 0.085, 0.095, 1.0), metallic=0.85, roughness=0.42),
        "gunmetal": make_material("gunmetal", (0.09, 0.095, 0.105, 1.0), metallic=0.9, roughness=0.35),
        "polymer_dark": make_material("polymer_dark", (0.055, 0.055, 0.06, 1.0), metallic=0.05, roughness=0.72),
        "rust_metal": make_material("rust_metal", (0.25, 0.11, 0.055, 1.0), metallic=0.65, roughness=0.78),
        "rust_dark": make_material("rust_dark", (0.09, 0.06, 0.05, 1.0), metallic=0.6, roughness=0.85),
        "wood_dark": make_material("wood_dark", (0.18, 0.11, 0.065, 1.0), metallic=0.0, roughness=0.82),
        "wood_stock": make_material("wood_stock", (0.26, 0.13, 0.06, 1.0), metallic=0.0, roughness=0.55),
        "rubber_tire": make_material("rubber_tire", (0.035, 0.035, 0.038, 1.0), metallic=0.0, roughness=0.9),
        "military_green": make_material("military_green", (0.14, 0.19, 0.10, 1.0), metallic=0.2, roughness=0.65),
        "olive_warhead": make_material("olive_warhead", (0.18, 0.25, 0.11, 1.0), metallic=0.25, roughness=0.52),
        "sandbag_tan": make_material("sandbag_tan", (0.32, 0.28, 0.20, 1.0), metallic=0.0, roughness=0.92),
        "awning_canvas": make_material("awning_canvas", (0.22, 0.15, 0.10, 1.0), metallic=0.0, roughness=0.88),
        "amber_glow": make_material(
            "amber_glow",
            (1.0, 0.55, 0.15, 1.0),
            metallic=0.0,
            roughness=0.2,
            emission_color=(1.0, 0.52, 0.12, 1.0),
            emission_strength=5.5,
        ),
        "ember_glow": make_material(
            "ember_glow",
            (1.0, 0.32, 0.04, 1.0),
            metallic=0.0,
            roughness=0.4,
            emission_color=(1.0, 0.30, 0.03, 1.0),
            emission_strength=7.5,
        ),
        "led_green": make_material(
            "led_green",
            (0.1, 0.9, 0.25, 1.0),
            metallic=0.0,
            roughness=0.2,
            emission_color=(0.1, 0.95, 0.25, 1.0),
            emission_strength=4.5,
        ),
        "lamp_warm": make_material(
            "lamp_warm",
            (1.0, 0.75, 0.35, 1.0),
            metallic=0.0,
            roughness=0.2,
            emission_color=(1.0, 0.72, 0.30, 1.0),
            emission_strength=6.0,
        ),
        "scope_glass": make_material("scope_glass", (0.05, 0.14, 0.20, 1.0), metallic=0.1, roughness=0.08),
    }


def add_bevel(obj: bpy.types.Object, width: float = 0.008, segments: int = 2) -> None:
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(30.0)


def assign_mat(obj: bpy.types.Object, mat: bpy.types.Material) -> None:
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_box(
    parts: list[bpy.types.Object],
    name: str,
    size: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    bevel: float = 0.008,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0.0:
        add_bevel(obj, width=bevel, segments=2)
    assign_mat(obj, mat)
    parts.append(obj)
    return obj


def add_cyl(
    parts: list[bpy.types.Object],
    name: str,
    radius: float,
    depth: float,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    axis: str = "Z",
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    verts: int = 24,
    bevel: float = 0.004,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    if axis == "X":
        obj.rotation_euler = (0.0, math.radians(90.0), 0.0)
    elif axis == "Y":
        obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    if rot_deg != (0.0, 0.0, 0.0):
        eul = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
        obj.rotation_euler = (eul.to_matrix() @ obj.rotation_euler.to_matrix()).to_euler()
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0.0:
        add_bevel(obj, width=bevel, segments=1)
    assign_mat(obj, mat)
    parts.append(obj)
    return obj


def add_cone(
    parts: list[bpy.types.Object],
    name: str,
    r1: float,
    r2: float,
    depth: float,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    axis: str = "X",
    verts: int = 24,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    if axis == "X":
        obj.rotation_euler = (0.0, math.radians(90.0), 0.0)
    elif axis == "Y":
        obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    assign_mat(obj, mat)
    parts.append(obj)
    return obj


def add_ico(
    parts: list[bpy.types.Object],
    name: str,
    radius: float,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    subdiv: int = 2,
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    parts.append(obj)
    return obj


def join_and_export(parts: list[bpy.types.Object], out_path: Path, smooth: bool = True) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    # Apply bevel modifiers before joining so materials and normals stay clean
    for p in parts:
        bpy.context.view_layer.objects.active = p
        for mod in list(p.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = out_path.stem
    if smooth:
        bpy.ops.object.shade_smooth()
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    return joined


# ---------------------------------------------------------------------------
# 1. HIDEOUT PROPS (4 GLBs, base at Z=0 in Blender -> Y=0 in glTF)
# ---------------------------------------------------------------------------

def build_caravan(pal: dict[str, bpy.types.Material], out_dir: Path) -> None:
    parts: list[bpy.types.Object] = []
    # Wheels (radius 0.34m -> center Z=0.34)
    for wx in (-1.35, 1.15):
        for wy in (-0.98, 0.98):
            add_cyl(parts, f"tire_{wx}_{wy}", 0.34, 0.22, (wx, wy, 0.34), pal["rubber_tire"], axis="Y", verts=28, bevel=0.015)
            add_cyl(parts, f"rim_{wx}_{wy}", 0.19, 0.24, (wx, wy, 0.34), pal["dark_metal"], axis="Y", verts=20, bevel=0.008)

    # Chassis & hitch
    add_box(parts, "chassis", (4.3, 1.85, 0.14), (0.0, 0.0, 0.42), pal["dark_metal"], bevel=0.015)
    add_box(parts, "hitch_l", (0.75, 0.08, 0.08), (2.35, -0.25, 0.42), pal["dark_metal"], rot_deg=(0, 0, -18), bevel=0.008)
    add_box(parts, "hitch_r", (0.75, 0.08, 0.08), (2.35, 0.25, 0.42), pal["dark_metal"], rot_deg=(0, 0, 18), bevel=0.008)
    add_cyl(parts, "jack", 0.04, 0.42, (2.55, 0.0, 0.21), pal["rust_metal"], axis="Z", bevel=0.005)

    # Main caravan body (~4.5m X, 2.05m Y, 1.65m Z)
    add_box(parts, "body_main", (4.45, 2.04, 1.48), (-0.05, 0.0, 1.24), pal["caravan_body"], bevel=0.06)
    # Curved roof cap
    add_box(parts, "roof_cap", (4.25, 1.86, 0.26), (-0.05, 0.0, 2.02), pal["caravan_body"], bevel=0.09)
    # Side rust/amber stripe
    add_box(parts, "stripe", (4.47, 2.06, 0.22), (-0.05, 0.0, 1.15), pal["caravan_stripe"], bevel=0.01)

    # Warm glowing amber windows (camera faces -Y)
    add_box(parts, "win_front", (0.06, 1.48, 0.56), (2.17, 0.0, 1.48), pal["amber_glow"], bevel=0.01)
    add_box(parts, "win_side_1", (0.95, 0.06, 0.52), (-1.15, -1.02, 1.46), pal["amber_glow"], bevel=0.01)
    add_box(parts, "win_side_2", (0.85, 0.06, 0.52), (0.25, -1.02, 1.46), pal["amber_glow"], bevel=0.01)
    add_box(parts, "win_rear", (0.06, 1.10, 0.44), (-2.27, 0.0, 1.48), pal["amber_glow"], bevel=0.01)

    # Side door + frame + window
    add_box(parts, "door_frame", (0.78, 0.06, 1.32), (1.35, -1.02, 1.18), pal["dark_metal"], bevel=0.01)
    add_box(parts, "door_win", (0.38, 0.08, 0.38), (1.35, -1.02, 1.52), pal["amber_glow"], bevel=0.008)

    # Awning extending toward -Y
    add_box(parts, "awning", (2.6, 1.15, 0.05), (-0.35, -1.55, 1.82), pal["awning_canvas"], rot_deg=(14, 0, 0), bevel=0.01)
    add_cyl(parts, "awning_pole_l", 0.025, 1.70, (-1.55, -2.05, 0.85), pal["dark_metal"], axis="Z", bevel=0.004)
    add_cyl(parts, "awning_pole_r", 0.025, 1.70, (0.85, -2.05, 0.85), pal["dark_metal"], axis="Z", bevel=0.004)

    # Roof rack + AC + spare cargo box
    add_box(parts, "rack_l", (3.2, 0.05, 0.06), (-0.1, -0.78, 2.20), pal["dark_metal"], bevel=0.005)
    add_box(parts, "rack_r", (3.2, 0.05, 0.06), (-0.1, 0.78, 2.20), pal["dark_metal"], bevel=0.005)
    for rx in (-1.4, -0.5, 0.4, 1.3):
        add_box(parts, f"rack_bar_{rx}", (0.05, 1.58, 0.05), (rx, 0.0, 2.20), pal["dark_metal"], bevel=0.005)
    add_box(parts, "ac_unit", (0.75, 0.70, 0.24), (0.55, 0.0, 2.24), pal["dark_metal"], bevel=0.03)
    add_box(parts, "roof_crate", (0.85, 0.65, 0.28), (-0.95, 0.1, 2.26), pal["military_green"], bevel=0.02)

    join_and_export(parts, out_dir / "caravan.glb")


def build_fire_barrel(pal: dict[str, bpy.types.Material], out_dir: Path) -> None:
    parts: list[bpy.types.Object] = []
    # Main 55-gallon drum (~0.75m diam -> r=0.375, height=0.92m)
    add_cyl(parts, "drum_body", 0.37, 0.92, (0.0, 0.0, 0.46), pal["rust_metal"], axis="Z", verts=32, bevel=0.01)
    # Rolled rims & 3 ribs
    for rz in (0.03, 0.28, 0.62, 0.91):
        add_cyl(parts, f"rib_{rz}", 0.39, 0.045, (0.0, 0.0, rz), pal["rust_dark"], axis="Z", verts=32, bevel=0.008)
    # Dark soot interior bed
    add_cyl(parts, "ember_bed", 0.34, 0.08, (0.0, 0.0, 0.86), pal["rust_dark"], axis="Z", verts=24, bevel=0.005)

    # Charred wood logs sticking out
    log_specs = [
        ((0.08, 0.04, 0.94), (25, 18, 15), 0.38),
        ((-0.09, -0.05, 0.96), (-22, -28, 45), 0.42),
        ((0.02, -0.09, 0.92), (-32, 12, -20), 0.36),
        ((-0.04, 0.08, 0.95), (28, -16, 70), 0.34),
    ]
    for i, (loc, rot, length) in enumerate(log_specs):
        add_cyl(parts, f"log_{i}", 0.055, length, loc, pal["wood_dark"], axis="Z", rot_deg=rot, verts=12, bevel=0.006)

    # Glowing orange emissive embers
    ember_locs = [
        (0.0, 0.0, 0.92, 0.13),
        (-0.12, 0.08, 0.90, 0.09),
        (0.11, -0.09, 0.90, 0.095),
        (0.07, 0.12, 0.89, 0.08),
        (-0.10, -0.11, 0.89, 0.085),
    ]
    for i, (ex, ey, ez, er) in enumerate(ember_locs):
        add_ico(parts, f"ember_{i}", er, (ex, ey, ez), pal["ember_glow"], subdiv=1, scale=(1.1, 0.9, 0.75))

    join_and_export(parts, out_dir / "fire_barrel.glb")


def build_workbench(pal: dict[str, bpy.types.Material], out_dir: Path) -> None:
    parts: list[bpy.types.Object] = []
    # Table legs (2.2m wide X, 0.95m deep Y, 0.88m table height)
    for lx in (-1.02, 1.02):
        for ly in (-0.42, 0.42):
            add_box(parts, f"leg_{lx}_{ly}", (0.07, 0.07, 0.86), (lx, ly, 0.43), pal["dark_metal"], bevel=0.006)
    # Lower shelf + frame
    add_box(parts, "lower_shelf", (2.06, 0.84, 0.04), (0.0, 0.0, 0.24), pal["wood_dark"], bevel=0.008)
    # Thick wooden tabletop
    add_box(parts, "tabletop", (2.20, 0.95, 0.07), (0.0, 0.0, 0.88), pal["wood_stock"], bevel=0.012)

    # Back pegboard & uprights
    for lx in (-1.02, 1.02):
        add_box(parts, f"upright_{lx}", (0.05, 0.05, 0.68), (lx, 0.42, 1.24), pal["dark_metal"], bevel=0.005)
    add_box(parts, "pegboard", (2.04, 0.04, 0.62), (0.0, 0.42, 1.24), pal["rust_dark"], bevel=0.008)

    # Green military radio + whip antenna + glowing status LEDs
    add_box(parts, "radio_body", (0.42, 0.28, 0.26), (-0.65, 0.15, 1.045), pal["military_green"], bevel=0.015)
    add_cyl(parts, "radio_dial_1", 0.035, 0.03, (-0.75, 0.0, 1.04), pal["dark_metal"], axis="Y", bevel=0.004)
    add_cyl(parts, "radio_dial_2", 0.035, 0.03, (-0.58, 0.0, 1.04), pal["dark_metal"], axis="Y", bevel=0.004)
    add_cyl(parts, "radio_antenna", 0.010, 0.82, (-0.80, 0.22, 1.56), pal["dark_metal"], axis="Z", verts=12, bevel=0.002)
    add_box(parts, "radio_led_1", (0.025, 0.02, 0.025), (-0.52, 0.01, 1.11), pal["led_green"], bevel=0.002)
    add_box(parts, "radio_led_2", (0.025, 0.02, 0.025), (-0.48, 0.01, 1.11), pal["amber_glow"], bevel=0.002)

    # Ammo crates on lower shelf & tabletop
    add_box(parts, "ammo_crate_1", (0.48, 0.32, 0.24), (-0.45, 0.0, 0.38), pal["military_green"], bevel=0.012)
    add_box(parts, "ammo_crate_2", (0.44, 0.28, 0.22), (0.10, -0.05, 0.37), pal["wood_dark"], bevel=0.012)
    add_box(parts, "ammo_box_top", (0.34, 0.18, 0.18), (0.15, -0.10, 1.00), pal["military_green"], rot_deg=(0, 0, 12), bevel=0.01)

    # Portable generator on right side of bench
    add_box(parts, "generator", (0.48, 0.38, 0.36), (0.72, 0.08, 1.095), pal["rust_metal"], bevel=0.02)
    add_cyl(parts, "gen_tank", 0.09, 0.36, (0.72, 0.08, 1.29), pal["dark_metal"], axis="X", bevel=0.008)

    # Articulated warm work lamp
    add_cyl(parts, "lamp_base", 0.09, 0.04, (0.45, 0.28, 0.935), pal["dark_metal"], axis="Z", bevel=0.005)
    add_cyl(parts, "lamp_arm_1", 0.015, 0.38, (0.45, 0.25, 1.12), pal["dark_metal"], axis="Z", rot_deg=(12, -15, 0), bevel=0.002)
    add_cone(parts, "lamp_shade", 0.11, 0.04, 0.16, (0.36, 0.14, 1.30), pal["dark_metal"], axis="Z")
    add_ico(parts, "lamp_bulb", 0.045, (0.36, 0.14, 1.25), pal["lamp_warm"], subdiv=1)

    join_and_export(parts, out_dir / "workbench.glb")


def build_barrels_cluster(pal: dict[str, bpy.types.Material], out_dir: Path) -> None:
    parts: list[bpy.types.Object] = []
    # 3 ribbed rusty oil drums
    drum_positions = [(-0.48, 0.18, 0.45), (0.28, 0.26, 0.45), (-0.12, -0.35, 0.45)]
    for i, (dx, dy, dz) in enumerate(drum_positions):
        mat = pal["rust_metal"] if i != 1 else pal["military_green"]
        add_cyl(parts, f"drum_{i}", 0.30, 0.90, (dx, dy, dz), mat, axis="Z", verts=28, bevel=0.008)
        for rz in (0.04, 0.32, 0.60, 0.88):
            add_cyl(parts, f"drum_{i}_rib_{rz}", 0.315, 0.035, (dx, dy, rz), pal["rust_dark"], axis="Z", verts=28, bevel=0.005)

    # Wooden supply crate
    add_box(parts, "crate", (0.64, 0.56, 0.52), (0.65, -0.22, 0.26), pal["wood_dark"], rot_deg=(0, 0, -14), bevel=0.015)
    add_box(parts, "crate_band", (0.66, 0.58, 0.06), (0.65, -0.22, 0.44), pal["dark_metal"], rot_deg=(0, 0, -14), bevel=0.005)

    # Jerrycan on top of crate
    add_box(parts, "jerrycan", (0.20, 0.34, 0.42), (0.64, -0.22, 0.73), pal["rust_metal"], rot_deg=(0, 0, 22), bevel=0.025)
    add_cyl(parts, "jerry_spout", 0.025, 0.08, (0.72, -0.18, 0.95), pal["dark_metal"], axis="Z", bevel=0.004)

    # Sandbags at base
    sandbag_locs = [
        (-0.62, -0.45, 0.10, 12),
        (-0.18, -0.68, 0.10, -8),
        (0.28, -0.64, 0.10, 18),
        (-0.38, -0.58, 0.26, 4),
    ]
    for i, (sx, sy, sz, rot_z) in enumerate(sandbag_locs):
        add_box(parts, f"sandbag_{i}", (0.46, 0.26, 0.18), (sx, sy, sz), pal["sandbag_tan"], rot_deg=(0, 0, rot_z), bevel=0.05)

    join_and_export(parts, out_dir / "barrels_cluster.glb")


# ---------------------------------------------------------------------------
# 2. 6 DISTINCT 3D WEAPONS (+X forward, grip/pivot at (0, 0, 0))
# ---------------------------------------------------------------------------

def build_wpn_pistol(pal: dict[str, bpy.types.Material], out_dir: Path) -> None:
    parts: list[bpy.types.Object] = []
    # Grip centered at (0, 0, 0)
    add_box(parts, "grip", (0.048, 0.032, 0.125), (-0.01, 0.0, -0.025), pal["polymer_dark"], rot_deg=(0, -14, 0), bevel=0.006)
    add_box(parts, "trigger_guard", (0.055, 0.018, 0.036), (0.045, 0.0, 0.018), pal["polymer_dark"], bevel=0.004)
    # Frame + Slide (~0.38m total length)
    add_box(parts, "frame", (0.28, 0.032, 0.032), (0.11, 0.0, 0.052), pal["polymer_dark"], bevel=0.005)
    add_box(parts, "slide", (0.31, 0.034, 0.040), (0.115, 0.0, 0.086), pal["gunmetal"], bevel=0.006)
    add_cyl(parts, "barrel", 0.011, 0.09, (0.29, 0.0, 0.084), pal["dark_metal"], axis="X", verts=16, bevel=0.002)
    add_box(parts, "rear_sight", (0.018, 0.022, 0.014), (-0.02, 0.0, 0.112), pal["dark_metal"], bevel=0.002)
    add_box(parts, "front_sight", (0.014, 0.010, 0.014), (0.25, 0.0, 0.112), pal["dark_metal"], bevel=0.002)
    join_and_export(parts, out_dir / "wpn_pistol.glb")


def build_wpn_shotgun(pal: dict[str, bpy.types.Material], out_dir: Path) -> None:
    parts: list[bpy.types.Object] = []
    # Grip at (0,0,0) + classic wood stock (-0.28..0.0)
    add_box(parts, "grip_neck", (0.10, 0.038, 0.055), (-0.01, 0.0, 0.01), pal["wood_stock"], rot_deg=(0, -18, 0), bevel=0.008)
    add_box(parts, "stock", (0.26, 0.042, 0.105), (-0.17, 0.0, -0.025), pal["wood_stock"], rot_deg=(0, -4, 0), bevel=0.01)
    add_box(parts, "buttpad", (0.025, 0.044, 0.115), (-0.30, 0.0, -0.03), pal["rubber_tire"], bevel=0.006)
    # Receiver
    add_box(parts, "receiver", (0.21, 0.046, 0.072), (0.12, 0.0, 0.048), pal["gunmetal"], bevel=0.008)
    add_box(parts, "trigger_guard", (0.06, 0.018, 0.032), (0.05, 0.0, 0.005), pal["dark_metal"], bevel=0.003)
    # Long barrel + underbarrel tube (~0.92m total: -0.31 to +0.61)
    add_cyl(parts, "barrel", 0.016, 0.46, (0.42, 0.0, 0.068), pal["gunmetal"], axis="X", verts=20, bevel=0.002)
    add_cyl(parts, "mag_tube", 0.014, 0.40, (0.39, 0.0, 0.036), pal["dark_metal"], axis="X", verts=20, bevel=0.002)
    # Distinct wooden pump forend
    add_cyl(parts, "wood_pump", 0.026, 0.18, (0.34, 0.0, 0.036), pal["wood_stock"], axis="X", verts=16, bevel=0.006)
    add_box(parts, "bead_sight", (0.012, 0.010, 0.012), (0.62, 0.0, 0.088), pal["amber_glow"], bevel=0.002)
    join_and_export(parts, out_dir / "wpn_shotgun.glb")


def build_wpn_smg(pal: dict[str, bpy.types.Material], out_dir: Path) -> None:
    parts: list[bpy.types.Object] = []
    # Grip at (0,0,0)
    add_box(parts, "grip", (0.046, 0.034, 0.125), (0.0, 0.0, -0.02), pal["polymer_dark"], rot_deg=(0, -12, 0), bevel=0.006)
    add_box(parts, "trigger_guard", (0.06, 0.018, 0.035), (0.05, 0.0, 0.018), pal["polymer_dark"], bevel=0.003)
    # Compact tactical receiver
    add_box(parts, "receiver", (0.28, 0.048, 0.078), (0.11, 0.0, 0.068), pal["gunmetal"], bevel=0.008)
    # Folding compact stock (-0.17..0.0)
    add_box(parts, "stock_arm", (0.16, 0.022, 0.024), (-0.10, 0.0, 0.072), pal["dark_metal"], bevel=0.004)
    add_box(parts, "stock_butt", (0.03, 0.036, 0.11), (-0.18, 0.0, 0.035), pal["polymer_dark"], bevel=0.005)
    # Distinct long vertical stick magazine
    add_box(parts, "stick_mag", (0.042, 0.028, 0.21), (0.125, 0.0, -0.065), pal["dark_metal"], rot_deg=(0, 4, 0), bevel=0.004)
    # Top rail + red-dot optic
    add_box(parts, "top_rail", (0.24, 0.026, 0.014), (0.12, 0.0, 0.114), pal["dark_metal"], bevel=0.002)
    add_cyl(parts, "red_dot", 0.018, 0.065, (0.11, 0.0, 0.142), pal["polymer_dark"], axis="X", verts=16, bevel=0.003)
    # Thick cylindrical suppressor (~0.62m total: -0.19 to +0.43)
    add_cyl(parts, "suppressor", 0.024, 0.20, (0.34, 0.0, 0.068), pal["dark_metal"], axis="X", verts=22, bevel=0.004)
    join_and_export(parts, out_dir / "wpn_smg.glb")


def build_wpn_rifle(pal: dict[str, bpy.types.Material], out_dir: Path) -> None:
    parts: list[bpy.types.Object] = []
    # Long sniper/hunting stock (-0.32..+0.36) + grip at (0,0,0)
    add_box(parts, "grip_neck", (0.09, 0.038, 0.06), (-0.01, 0.0, 0.005), pal["wood_stock"], rot_deg=(0, -20, 0), bevel=0.008)
    add_box(parts, "stock_rear", (0.28, 0.042, 0.11), (-0.18, 0.0, -0.02), pal["wood_stock"], rot_deg=(0, -3, 0), bevel=0.01)
    add_box(parts, "cheek_rest", (0.14, 0.044, 0.032), (-0.17, 0.0, 0.048), pal["polymer_dark"], bevel=0.008)
    add_box(parts, "forend", (0.34, 0.044, 0.056), (0.20, 0.0, 0.040), pal["wood_stock"], bevel=0.008)
    # Receiver + bolt handle
    add_cyl(parts, "receiver", 0.024, 0.22, (0.11, 0.0, 0.072), pal["gunmetal"], axis="X", verts=20, bevel=0.004)
    add_cyl(parts, "bolt_knob", 0.010, 0.05, (0.08, -0.03, 0.072), pal["dark_metal"], axis="Y", verts=12, bevel=0.003)
    # Long sniper barrel + muzzle brake (~1.22m total: -0.32 to +0.90)
    add_cyl(parts, "barrel", 0.014, 0.64, (0.54, 0.0, 0.074), pal["gunmetal"], axis="X", verts=20, bevel=0.002)
    add_box(parts, "muzzle_brake", (0.065, 0.032, 0.032), (0.87, 0.0, 0.074), pal["dark_metal"], bevel=0.004)
    # Mounted telescopic scope
    add_box(parts, "scope_ring_1", (0.022, 0.028, 0.042), (0.06, 0.0, 0.110), pal["dark_metal"], bevel=0.003)
    add_box(parts, "scope_ring_2", (0.022, 0.028, 0.042), (0.18, 0.0, 0.110), pal["dark_metal"], bevel=0.003)
    add_cyl(parts, "scope_tube", 0.019, 0.30, (0.12, 0.0, 0.138), pal["polymer_dark"], axis="X", verts=20, bevel=0.003)
    add_cyl(parts, "scope_bell", 0.028, 0.07, (0.26, 0.0, 0.138), pal["polymer_dark"], axis="X", verts=20, bevel=0.004)
    add_cyl(parts, "scope_lens", 0.024, 0.01, (0.295, 0.0, 0.138), pal["scope_glass"], axis="X", verts=20, bevel=0.001)
    join_and_export(parts, out_dir / "wpn_rifle.glb")


def build_wpn_assault_rifle(pal: dict[str, bpy.types.Material], out_dir: Path) -> None:
    parts: list[bpy.types.Object] = []
    # Tactical pistol grip at (0,0,0)
    add_box(parts, "grip", (0.046, 0.034, 0.125), (0.0, 0.0, -0.02), pal["polymer_dark"], rot_deg=(0, -16, 0), bevel=0.006)
    add_box(parts, "trigger_guard", (0.06, 0.018, 0.032), (0.05, 0.0, 0.018), pal["dark_metal"], bevel=0.003)
    # Buttstock (-0.28..0.0)
    add_cyl(parts, "buffer_tube", 0.018, 0.22, (-0.12, 0.0, 0.068), pal["dark_metal"], axis="X", verts=16, bevel=0.003)
    add_box(parts, "buttstock", (0.16, 0.040, 0.125), (-0.21, 0.0, 0.038), pal["polymer_dark"], bevel=0.008)
    # Upper/Lower receiver + full top carry rail
    add_box(parts, "receiver", (0.22, 0.046, 0.078), (0.11, 0.0, 0.068), pal["gunmetal"], bevel=0.007)
    add_box(parts, "carry_rail", (0.42, 0.028, 0.018), (0.20, 0.0, 0.116), pal["dark_metal"], bevel=0.003)
    add_box(parts, "rear_flip_sight", (0.028, 0.024, 0.024), (0.01, 0.0, 0.134), pal["dark_metal"], bevel=0.002)
    add_box(parts, "front_flip_sight", (0.024, 0.022, 0.026), (0.39, 0.0, 0.135), pal["dark_metal"], bevel=0.002)
    # Curved banana magazine (3 overlapping angled segments)
    add_box(parts, "mag_top", (0.058, 0.028, 0.085), (0.135, 0.0, 0.005), pal["polymer_dark"], rot_deg=(0, 8, 0), bevel=0.004)
    add_box(parts, "mag_mid", (0.056, 0.028, 0.085), (0.148, 0.0, -0.055), pal["polymer_dark"], rot_deg=(0, 18, 0), bevel=0.004)
    add_box(parts, "mag_bot", (0.054, 0.028, 0.080), (0.170, 0.0, -0.110), pal["polymer_dark"], rot_deg=(0, 28, 0), bevel=0.004)
    # Handguard + Barrel + Flash hider (~0.95m total: -0.29 to +0.66)
    add_box(parts, "handguard", (0.22, 0.044, 0.056), (0.33, 0.0, 0.072), pal["polymer_dark"], bevel=0.008)
    add_cyl(parts, "barrel", 0.013, 0.24, (0.54, 0.0, 0.072), pal["gunmetal"], axis="X", verts=18, bevel=0.002)
    add_cyl(parts, "flash_hider", 0.017, 0.055, (0.64, 0.0, 0.072), pal["dark_metal"], axis="X", verts=16, bevel=0.003)
    join_and_export(parts, out_dir / "wpn_assault_rifle.glb")


def build_wpn_rpg(pal: dict[str, bpy.types.Material], out_dir: Path) -> None:
    parts: list[bpy.types.Object] = []
    # Main grip at (0,0,0) + rear grip
    add_box(parts, "grip_front", (0.046, 0.032, 0.125), (0.0, 0.0, -0.025), pal["polymer_dark"], rot_deg=(0, -12, 0), bevel=0.006)
    add_box(parts, "grip_rear", (0.042, 0.030, 0.110), (-0.18, 0.0, -0.02), pal["polymer_dark"], rot_deg=(0, -8, 0), bevel=0.005)
    # Long RPG-7 shoulder tube (-0.54..+0.40)
    add_cyl(parts, "tube_main", 0.032, 0.94, (-0.07, 0.0, 0.065), pal["dark_metal"], axis="X", verts=24, bevel=0.004)
    # Wooden heat shield wrap
    add_cyl(parts, "wood_shield", 0.039, 0.34, (-0.12, 0.0, 0.065), pal["wood_stock"], axis="X", verts=22, bevel=0.006)
    # Flared rear exhaust cone (-0.63..-0.54)
    add_cone(parts, "exhaust_flare", 0.058, 0.032, 0.11, (-0.58, 0.0, 0.065), pal["rust_metal"], axis="X", verts=24)
    # Distinct olive-green conical warhead at tip (+0.40..+0.65, total ~1.28m)
    add_cyl(parts, "warhead_neck", 0.022, 0.08, (0.43, 0.0, 0.065), pal["dark_metal"], axis="X", verts=18, bevel=0.002)
    add_cone(parts, "warhead_base", 0.024, 0.065, 0.09, (0.50, 0.0, 0.065), pal["olive_warhead"], axis="X", verts=24)
    add_cone(parts, "warhead_nose", 0.065, 0.012, 0.14, (0.61, 0.0, 0.065), pal["olive_warhead"], axis="X", verts=24)
    join_and_export(parts, out_dir / "wpn_rpg.glb")


# ---------------------------------------------------------------------------
# 3. SIDE-BY-SIDE PREVIEW RENDER (preview_models.png)
# ---------------------------------------------------------------------------

def render_preview(out_dir: Path, preview_path: Path) -> None:
    clear_scene()
    pal = get_palette()

    # Dark studio floor
    bpy.ops.mesh.primitive_plane_add(size=30.0, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.name = "studio_floor"
    assign_mat(floor, make_material("studio_floor", (0.04, 0.045, 0.055, 1.0), metallic=0.1, roughness=0.75))

    # Import all 4 hideout props on back row (Y = +1.8), 6 weapons on front row (Y = -2.2, scaled 2.2x)
    hideout_files = [
        ("caravan.glb", (-4.4, 2.1, 0.0), 0.72),
        ("fire_barrel.glb", (-0.9, 2.1, 0.0), 1.15),
        ("workbench.glb", (1.7, 2.1, 0.0), 0.95),
        ("barrels_cluster.glb", (4.6, 2.1, 0.0), 0.95),
    ]
    weapon_files = [
        ("wpn_pistol.glb", (-5.5, -2.0, 0.55), 2.3),
        ("wpn_shotgun.glb", (-3.5, -2.0, 0.55), 1.9),
        ("wpn_smg.glb", (-1.2, -2.0, 0.55), 2.1),
        ("wpn_rifle.glb", (0.8, -2.0, 0.55), 1.75),
        ("wpn_assault_rifle.glb", (3.1, -2.0, 0.55), 1.85),
        ("wpn_rpg.glb", (5.3, -2.0, 0.55), 1.7),
    ]

    for fname, loc, sc in hideout_files + weapon_files:
        glb_path = out_dir / fname
        if glb_path.exists():
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=str(glb_path))
            imported = [o for o in bpy.data.objects if o not in before]
            for obj in imported:
                if obj.parent is None:
                    obj.location = (obj.location.x + loc[0], obj.location.y + loc[1], obj.location.z + loc[2])
                    obj.scale = (obj.scale.x * sc, obj.scale.y * sc, obj.scale.z * sc)

    # Studio lighting
    bpy.ops.object.light_add(type="SUN", location=(4.0, -6.0, 10.0))
    sun = bpy.context.active_object
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(48), math.radians(12), math.radians(-24))

    bpy.ops.object.light_add(type="AREA", location=(-4.0, -5.0, 5.0))
    fill = bpy.context.active_object
    fill.data.energy = 260.0
    fill.data.size = 6.0
    fill.data.color = (0.78, 0.88, 1.0)
    fill.rotation_euler = (math.radians(55), 0.0, math.radians(-30))

    bpy.ops.object.light_add(type="POINT", location=(-1.1, 1.8, 1.6))
    warm = bpy.context.active_object
    warm.data.energy = 80.0
    warm.data.color = (1.0, 0.55, 0.2)

    # Camera framing both rows cleanly
    bpy.ops.object.camera_add(location=(0.1, -13.0, 5.5))
    cam = bpy.context.active_object
    cam.rotation_euler = (math.radians(66.0), 0.0, 0.0)
    cam.data.lens = 28.0
    bpy.context.scene.camera = cam

    # World dark ambient
    world = bpy.data.worlds.get("World") or bpy.data.worlds.new("World")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.04, 0.045, 0.06, 1.0)
        bg.inputs["Strength"].default_value = 0.8

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.filepath = str(preview_path)
    bpy.ops.render.render(write_still=True)


def main() -> None:
    argv = sys.argv
    out_arg = "assets/models"
    if "--" in argv:
        extra = argv[argv.index("--") + 1 :]
        if extra:
            out_arg = extra[0]

    out_dir = Path(out_arg).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    preview_path = Path.cwd() / "preview_models.png"

    pal = get_palette()
    builders = [
        build_caravan,
        build_fire_barrel,
        build_workbench,
        build_barrels_cluster,
        build_wpn_pistol,
        build_wpn_shotgun,
        build_wpn_smg,
        build_wpn_rifle,
        build_wpn_assault_rifle,
        build_wpn_rpg,
    ]
    for fn in builders:
        clear_scene()
        pal = get_palette()
        fn(pal, out_dir)

    render_preview(out_dir, preview_path)
    print(f"Built 10 GLB models in {out_dir} and rendered {preview_path}")


if __name__ == "__main__":
    main()
