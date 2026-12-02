import math
import os
import bpy
import bmesh
import mathutils

ROOT = os.path.abspath(os.path.dirname(os.path.dirname(__file__)))
WEAPONS_OUT = os.path.join(ROOT, "assets", "ui", "weapons")
ATTACH_OUT = os.path.join(ROOT, "assets", "ui", "attachments")

WEAPONS = [
    ("wpn_pistol.glb", "pistol.png"),
    ("wpn_shotgun.glb", "shotgun.png"),
    ("wpn_smg.glb", "smg.png"),
    ("wpn_rifle.glb", "rifle.png"),
    ("wpn_assault_rifle.glb", "assault_rifle.png"),
    ("wpn_rpg.glb", "rpg.png"),
]


def ensure_dirs():
    os.makedirs(WEAPONS_OUT, exist_ok=True)
    os.makedirs(ATTACH_OUT, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    try:
        scene.cycles.use_denoising = True
    except Exception:
        pass
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"

    # Subtle ambient world so dark metals retain readable form
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.04, 0.05, 0.07, 1.0)
        bg.inputs[1].default_value = 0.25

    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        try:
            scene.view_settings.view_transform = "Filmic"
        except Exception:
            pass
    scene.view_settings.exposure = 0.2
    return scene


def make_pbr_mat(name, base_color, metallic=0.85, roughness=0.35, emission=None, emission_strength=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if "Alpha" in bsdf.inputs:
            bsdf.inputs["Alpha"].default_value = alpha
        if emission is not None and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def get_meshes_bounds(objs):
    pts = []
    for obj in objs:
        if obj.type != "MESH":
            continue
        for corner in obj.bound_box:
            pts.append(obj.matrix_world @ mathutils.Vector(corner))
    if not pts:
        return mathutils.Vector((0, 0, 0)), mathutils.Vector((1, 1, 1))
    min_v = mathutils.Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    max_v = mathutils.Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return min_v, max_v


def setup_studio_lights(center, radius):
    def add_area(name, loc, energy, color, size):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.color = color
        ldata.size = size
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        bpy.context.scene.collection.objects.link(lobj)
        lobj.location = loc
        direction = center - loc
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lobj

    scale = max(radius, 0.05)
    # 1. Warm amber key light (front-right-above)
    add_area(
        "KeyLight",
        center + mathutils.Vector((1.4 * scale, -2.2 * scale, 1.5 * scale)),
        energy=32.0 * (scale ** 2),
        color=(1.0, 0.78, 0.48),
        size=1.8 * scale,
    )
    # 2. Cool cyan rim light (back-top-left)
    add_area(
        "RimLight",
        center + mathutils.Vector((-1.1 * scale, 2.1 * scale, 1.6 * scale)),
        energy=42.0 * (scale ** 2),
        color=(0.25, 0.85, 1.0),
        size=1.5 * scale,
    )
    # 3. Soft fill light (front-left-low)
    add_area(
        "FillLight",
        center + mathutils.Vector((-1.8 * scale, -1.9 * scale, -0.4 * scale)),
        energy=12.0 * (scale ** 2),
        color=(0.76, 0.84, 1.0),
        size=2.6 * scale,
    )


def frame_camera(objs, res_x, res_y, view_dir=(0.28, -0.92, 0.22), fill_ratio=0.84):
    scene = bpy.context.scene
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100

    min_v, max_v = get_meshes_bounds(objs)
    center = (min_v + max_v) * 0.5
    radius = (max_v - min_v).length * 0.5

    cam_data = bpy.data.cameras.new("StudioCam")
    cam_data.lens = 55.0
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.001
    cam_data.clip_end = 100.0
    cam_obj = bpy.data.objects.new("StudioCam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    vdir = mathutils.Vector(view_dir).normalized()
    # Camera looks at center from center + vdir * d
    rot_quat = (-vdir).to_track_quat("-Z", "Y")
    cam_obj.rotation_euler = rot_quat.to_euler()

    # Project actual mesh vertices onto camera axes to fit snugly
    inv_rot = rot_quat.inverted()
    xs, ys, zs = [], [], []
    for obj in objs:
        if obj.type != "MESH":
            continue
        mw = obj.matrix_world
        for v in obj.data.vertices:
            p = inv_rot @ ((mw @ v.co) - center)
            xs.append(p.x)
            ys.append(p.y)
            zs.append(p.z)

    aspect = res_x / float(res_y)
    half_fov_x = math.atan((cam_data.sensor_width * 0.5) / cam_data.lens)
    half_fov_y = math.atan((cam_data.sensor_width * 0.5 / aspect) / cam_data.lens)

    tan_x = math.tan(half_fov_x) * fill_ratio
    tan_y = math.tan(half_fov_y) * fill_ratio

    req_d = 0.1
    for x, y, z in zip(xs, ys, zs):
        # In camera local space, camera is at (0, 0, +d), looking toward -Z.
        # So depth from camera is (d - z).
        dx = abs(x) / tan_x + z
        dy = abs(y) / tan_y + z
        if dx > req_d:
            req_d = dx
        if dy > req_d:
            req_d = dy

    cam_obj.location = center + vdir * req_d
    setup_studio_lights(center, radius)


def render_weapon(glb_name, out_name):
    scene = reset_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, glb_name))
    meshes = [o for o in scene.objects if o.type == "MESH"]
    # Slight specular lift on dark weapon materials so 3-point lighting pops
    for obj in meshes:
        for slot in obj.material_slots:
            mat = slot.material
            if mat and mat.use_nodes:
                bsdf = mat.node_tree.nodes.get("Principled BSDF")
                if bsdf:
                    r = bsdf.inputs["Roughness"].default_value
                    bsdf.inputs["Roughness"].default_value = min(r, 0.48)
    frame_camera(meshes, 320, 180, view_dir=(0.24, -0.94, 0.20), fill_ratio=0.86)
    scene.render.filepath = os.path.join(WEAPONS_OUT, out_name)
    bpy.ops.render.render(write_still=True)


def add_box(name, size, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, bevel=0.002):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        bev = obj.modifiers.new("Bevel", "BEVEL")
        bev.width = bevel
        bev.segments = 2
    if mat:
        obj.data.materials.append(mat)
    return obj


def add_cyl(name, radius, depth, loc=(0, 0, 0), rot=(0, 0, 0), vertices=32, mat=None, bevel=0.001):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if bevel > 0:
        bev = obj.modifiers.new("Bevel", "BEVEL")
        bev.width = bevel
        bev.segments = 2
    if mat:
        obj.data.materials.append(mat)
    return obj


def build_laser():
    gunmetal = make_pbr_mat("Gunmetal", (0.14, 0.16, 0.19), metallic=0.88, roughness=0.30)
    dark_polymer = make_pbr_mat("DarkPolymer", (0.07, 0.08, 0.10), metallic=0.15, roughness=0.52)
    chrome = make_pbr_mat("Chrome", (0.72, 0.75, 0.78), metallic=0.95, roughness=0.18)
    red_lens = make_pbr_mat("RedLens", (0.95, 0.05, 0.05), metallic=0.1, roughness=0.08, emission=(1.0, 0.08, 0.05), emission_strength=6.0)
    brass = make_pbr_mat("Brass", (0.78, 0.58, 0.22), metallic=0.9, roughness=0.25)

    objs = []
    # Main housing
    objs.append(add_box("LaserBody", (0.095, 0.036, 0.032), (0, 0, 0), mat=gunmetal, bevel=0.003))
    # Top rail clamp
    objs.append(add_box("RailClamp", (0.068, 0.030, 0.014), (-0.005, 0, 0.022), mat=dark_polymer, bevel=0.002))
    # Clamp bolts
    for bx in (-0.024, 0.014):
        objs.append(add_cyl("ClampBolt", 0.0045, 0.036, (bx, 0, 0.022), (math.pi / 2, 0, 0), 16, mat=chrome, bevel=0.0005))
    # Front emitter shroud
    objs.append(add_cyl("EmitterShroud", 0.0145, 0.026, (0.054, 0, -0.002), (0, math.pi / 2, 0), 32, mat=gunmetal, bevel=0.0015))
    # Red laser lens
    objs.append(add_cyl("LaserLens", 0.0105, 0.006, (0.066, 0, -0.002), (0, math.pi / 2, 0), 32, mat=red_lens, bevel=0.0005))
    # Top activation switch
    objs.append(add_box("SwitchPad", (0.028, 0.020, 0.006), (0.018, 0, 0.018), mat=dark_polymer, bevel=0.001))
    # Side windage/elevation dials
    objs.append(add_cyl("WindageDial", 0.006, 0.008, (0.022, -0.020, 0.0), (math.pi / 2, 0, 0), 20, mat=brass, bevel=0.0008))
    objs.append(add_cyl("BatteryCap", 0.012, 0.012, (-0.051, 0, -0.002), (0, math.pi / 2, 0), 24, mat=dark_polymer, bevel=0.001))
    return objs


def build_red_dot():
    anodized = make_pbr_mat("AnodizedBlack", (0.11, 0.12, 0.14), metallic=0.85, roughness=0.28)
    steel = make_pbr_mat("Steel", (0.45, 0.48, 0.52), metallic=0.92, roughness=0.24)
    glass = make_pbr_mat("OpticGlass", (0.18, 0.45, 0.65), metallic=0.05, roughness=0.04, alpha=0.35)
    red_dot_mat = make_pbr_mat("RedDot", (1.0, 0.05, 0.05), metallic=0.0, roughness=0.1, emission=(1.0, 0.08, 0.04), emission_strength=14.0)

    objs = []
    # Base rail mount
    objs.append(add_box("MountBase", (0.078, 0.036, 0.014), (0, 0, -0.026), mat=anodized, bevel=0.002))
    # Clamp nut
    objs.append(add_cyl("MountNut", 0.006, 0.042, (0, 0, -0.026), (math.pi / 2, 0, 0), 16, mat=steel, bevel=0.0008))
    # Lower optic deck
    objs.append(add_box("OpticDeck", (0.072, 0.034, 0.012), (0, 0, -0.013), mat=anodized, bevel=0.002))
    # Protective open-frame reflex hood (low side walls + thin top arch so reticle is clearly visible)
    objs.append(add_box("HoodLeft", (0.046, 0.0045, 0.040), (0.004, -0.0165, 0.010), mat=anodized, bevel=0.0015))
    objs.append(add_box("HoodRight", (0.046, 0.0045, 0.040), (0.004, 0.0165, 0.010), mat=anodized, bevel=0.0015))
    objs.append(add_box("HoodTop", (0.046, 0.0375, 0.0055), (0.004, 0, 0.031), mat=anodized, bevel=0.0018))
    # Inner optic glass window
    objs.append(add_box("GlassLens", (0.0025, 0.028, 0.034), (0.016, 0, 0.010), rot=(0, 0.10, 0), mat=glass, bevel=0.0004))
    # Glowing red dot reticle floating in center
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.0038, location=(0.016, 0, 0.011))
    dot = bpy.context.active_object
    dot.data.materials.append(red_dot_mat)
    objs.append(dot)
    # Side turret
    objs.append(add_cyl("Turret", 0.0065, 0.008, (-0.012, -0.021, -0.010), (math.pi / 2, 0, 0), 20, mat=steel, bevel=0.0008))
    return objs


def build_flash_hider():
    steel = make_pbr_mat("ParkSteel", (0.28, 0.30, 0.33), metallic=0.92, roughness=0.26)
    dark_bore = make_pbr_mat("DarkBore", (0.04, 0.04, 0.05), metallic=0.80, roughness=0.45)
    heat_tint = make_pbr_mat("HeatTint", (0.38, 0.32, 0.28), metallic=0.92, roughness=0.22)

    objs = []
    # Rear threaded collar
    objs.append(add_cyl("RearCollar", 0.015, 0.022, (-0.042, 0, 0), (0, math.pi / 2, 0), 28, mat=steel, bevel=0.0015))
    # Wrench flats ring
    objs.append(add_cyl("WrenchHex", 0.0175, 0.014, (-0.026, 0, 0), (0, math.pi / 2, 0), 6, mat=heat_tint, bevel=0.0015))
    # Inner dark bore tube
    objs.append(add_cyl("InnerBore", 0.0085, 0.088, (0.004, 0, 0), (0, math.pi / 2, 0), 24, mat=dark_bore, bevel=0.0005))
    # Front crown ring
    objs.append(add_cyl("FrontCrown", 0.0145, 0.012, (0.044, 0, 0), (0, math.pi / 2, 0), 28, mat=steel, bevel=0.0015))
    # 5 radial cage prongs forming crisp flash-hider slots
    for i in range(5):
        ang = i * (2.0 * math.pi / 5.0) + 0.25
        y = math.cos(ang) * 0.0125
        z = math.sin(ang) * 0.0125
        objs.append(add_box(f"Prong_{i}", (0.062, 0.0052, 0.0052), (0.008, y, z), rot=(ang, 0, 0), mat=steel, bevel=0.001))
    return objs


def build_extended_mag():
    polymer = make_pbr_mat("MagPolymer", (0.12, 0.13, 0.15), metallic=0.20, roughness=0.44)
    steel_lip = make_pbr_mat("SteelLip", (0.34, 0.36, 0.40), metallic=0.90, roughness=0.25)
    brass = make_pbr_mat("BrassCartridge", (0.85, 0.65, 0.25), metallic=0.92, roughness=0.20)
    copper = make_pbr_mat("CopperBullet", (0.78, 0.38, 0.18), metallic=0.90, roughness=0.22)

    objs = []
    # Curved magazine body made of 5 angled overlapping segments for clean banana curve
    segs = 5
    for i in range(segs):
        t = i / float(segs - 1)
        angle = -0.08 - 0.34 * t
        z = 0.052 - 0.028 * i
        x = 0.004 * (i ** 1.45)
        w = 0.044
        thick = 0.023
        objs.append(add_box(f"MagSeg_{i}", (w, thick, 0.034), (x, 0, z), rot=(0, angle, 0), mat=polymer, bevel=0.002))
        # Grip ribs
        objs.append(add_box(f"MagRib_{i}", (w + 0.003, thick + 0.002, 0.005), (x, 0, z), rot=(0, angle, 0), mat=steel_lip, bevel=0.001))

    # Top steel feed lips
    objs.append(add_box("FeedLips", (0.042, 0.021, 0.016), (-0.002, 0, 0.070), rot=(0, -0.05, 0), mat=steel_lip, bevel=0.0015))
    # Visible top cartridge (brass casing + copper tip)
    objs.append(add_cyl("CartridgeCase", 0.0052, 0.026, (-0.002, 0, 0.079), (0, math.pi / 2 - 0.05, 0), 18, mat=brass, bevel=0.0005))
    objs.append(add_cyl("BulletTip", 0.0042, 0.012, (0.016, 0, 0.080), (0, math.pi / 2 - 0.05, 0), 18, mat=copper, bevel=0.001))

    # Flared tactical baseplate
    objs.append(add_box("BasePlate", (0.052, 0.028, 0.014), (0.034, 0, -0.072), rot=(0, -0.44, 0), mat=steel_lip, bevel=0.0025))
    return objs


def build_heavy_barrel():
    stainless = make_pbr_mat("FlutedSteel", (0.58, 0.62, 0.66), metallic=0.95, roughness=0.19)
    dark_flute = make_pbr_mat("DarkFlute", (0.14, 0.16, 0.19), metallic=0.88, roughness=0.34)
    bore = make_pbr_mat("Bore", (0.03, 0.03, 0.04), metallic=0.80, roughness=0.50)

    objs = []
    # Rear chamber block
    objs.append(add_cyl("Chamber", 0.020, 0.040, (-0.068, 0, 0), (0, math.pi / 2, 0), 32, mat=dark_flute, bevel=0.002))
    # Heavy barrel core
    objs.append(add_cyl("BarrelCore", 0.0135, 0.140, (0.016, 0, 0), (0, math.pi / 2, 0), 32, mat=dark_flute, bevel=0.0015))
    # 8 raised longitudinal fluted ribs
    for i in range(8):
        ang = i * (2.0 * math.pi / 8.0)
        y = math.cos(ang) * 0.0138
        z = math.sin(ang) * 0.0138
        objs.append(add_box(f"FluteRib_{i}", (0.105, 0.0042, 0.0042), (0.014, y, z), rot=(ang, 0, 0), mat=stainless, bevel=0.001))
    # Muzzle crown & dark bore tip
    objs.append(add_cyl("MuzzleCrown", 0.0155, 0.012, (0.082, 0, 0), (0, math.pi / 2, 0), 32, mat=stainless, bevel=0.002))
    objs.append(add_cyl("MuzzleBore", 0.007, 0.006, (0.087, 0, 0), (0, math.pi / 2, 0), 24, mat=bore, bevel=0.0005))
    return objs


def render_attachment(name, builder, view_dir=(0.45, -0.82, 0.35)):
    scene = reset_scene()
    objs = builder()
    frame_camera(objs, 160, 160, view_dir=view_dir, fill_ratio=0.82)
    scene.render.filepath = os.path.join(ATTACH_OUT, f"{name}.png")
    bpy.ops.render.render(write_still=True)


def main():
    ensure_dirs()
    for glb_name, out_name in WEAPONS:
        print(f"Rendering weapon: {glb_name} -> {out_name}")
        render_weapon(glb_name, out_name)

    attachments = [
        ("laser", build_laser, (0.45, -0.82, 0.35)),
        ("red_dot", build_red_dot, (0.86, -0.44, 0.25)),
        ("flash_hider", build_flash_hider, (0.45, -0.82, 0.35)),
        ("extended_mag", build_extended_mag, (0.45, -0.82, 0.35)),
        ("heavy_barrel", build_heavy_barrel, (0.45, -0.82, 0.35)),
    ]
    for name, builder, vdir in attachments:
        print(f"Rendering attachment: {name}.png")
        render_attachment(name, builder, vdir)
    print("Blender armory icon rendering complete.")


if __name__ == "__main__":
    main()
