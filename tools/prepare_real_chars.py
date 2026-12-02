#!/usr/bin/env python3
"""
Normalize, orient (+X facing in Godot, Y=0.0 feet), optimize (<=512px JPEG q=82,
decimated to 3K-8K tris), rig/animate, and export 7 real artist-sculpted 3D
skeletal characters to assets/models/chars/*.glb, plus render preview_real_3d_chars.png.

Run with:
  blender -b -P tools/prepare_real_chars.py
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DL_DIR = "/tmp/real_chars_dl"
OUT_DIR = os.path.join(ROOT_DIR, "assets", "models", "chars")
TMP_TEX_DIR = "/tmp/real_chars_tex"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(TMP_TEX_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_armature_and_meshes():
    arms = [o for o in bpy.data.objects if o.type == 'ARMATURE']
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    return arms, meshes


def world_mesh_bbox(meshes):
    deps = bpy.context.evaluated_depsgraph_get()
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for m in meshes:
        ev = m.evaluated_get(deps)
        me = ev.to_mesh()
        for v in me.vertices:
            wc = m.matrix_world @ v.co
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)
        ev.to_mesh_clear()
    return mins, maxs


def iter_action_fcurves(act):
    if hasattr(act, "layers"):
        for layer in act.layers:
            for strip in layer.strips:
                for cb in strip.channelbags:
                    for fc in cb.fcurves:
                        yield fc
    elif hasattr(act, "fcurves"):
        for fc in act.fcurves:
            yield fc


def scale_action_locations(act, factor):
    for fc in iter_action_fcurves(act):
        if fc.data_path.endswith(".location"):
            for kp in fc.keyframe_points:
                kp.co[1] *= factor
                kp.handle_left[1] *= factor
                kp.handle_right[1] *= factor


def clear_pose_to_rest(arm):
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()


def orient_and_scale_rig(arm, meshes, rot_z_rad, target_height, actions_to_scale=None):
    """Rotate character to face +X in Blender (which exports to +X in Godot),
    apply scale/rotation cleanly, and place feet at Z=0.0."""
    if bpy.context.active_object and bpy.context.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    clear_pose_to_rest(arm)

    # Record initial scale before applying
    old_scale = arm.scale[0]

    # Rotate armature around Z
    arm.rotation_mode = 'XYZ'
    arm.rotation_euler.z += rot_z_rad
    bpy.context.view_layer.update()

    # Apply rotation & scale to armature and child meshes
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    # Rescale bone location fcurves if arm had non-unit scale
    if actions_to_scale and abs(old_scale - 1.0) > 1e-4:
        for act in actions_to_scale:
            scale_action_locations(act, old_scale)

    bpy.context.view_layer.update()
    mins, maxs = world_mesh_bbox(meshes)
    cur_h = maxs.z - mins.z
    if cur_h > 1e-4:
        s = target_height / cur_h
        arm.scale = (s, s, s)
        bpy.context.view_layer.update()
        bpy.ops.object.select_all(action='DESELECT')
        arm.select_set(True)
        for m in meshes:
            m.select_set(True)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        if actions_to_scale and abs(s - 1.0) > 1e-4:
            for act in actions_to_scale:
                scale_action_locations(act, s)

    bpy.context.view_layer.update()
    mins, maxs = world_mesh_bbox(meshes)
    cx = 0.5 * (mins.x + maxs.x)
    cy = 0.5 * (mins.y + maxs.y)
    arm.location.x -= cx
    arm.location.y -= cy
    arm.location.z -= mins.z
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    bpy.context.view_layer.update()


def decimate_mesh(mesh_obj, target_tris):
    mesh_obj.data.calc_loop_triangles()
    cur_tris = len(mesh_obj.data.loop_triangles)
    if cur_tris <= target_tris:
        return
    ratio = max(0.15, min(0.95, target_tris / float(cur_tris)))
    mod = mesh_obj.modifiers.new(name="DecimateOpt", type='DECIMATE')
    mod.decimate_type = 'COLLAPSE'
    mod.ratio = ratio
    bpy.ops.object.select_all(action='DESELECT')
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def optimize_images_to_jpeg512(tint_rgb=None, tag="model"):
    """Resize all active mesh-referenced images to <=512px JPEG (q=82), optionally tinting."""
    scene = bpy.context.scene
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 82
    scene.render.image_settings.color_mode = 'RGB'

    used_images = set()
    for mat in bpy.data.materials:
        if not mat.use_nodes or not mat.node_tree:
            continue
        for node in mat.node_tree.nodes:
            if node.type == 'TEX_IMAGE' and node.image:
                used_images.add(node.image)

    for idx, img in enumerate(list(used_images)):
        w, h = img.size[0], img.size[1]
        if w == 0 or h == 0:
            continue
        if max(w, h) > 512:
            scale = 512.0 / max(w, h)
            nw = max(64, int(round(w * scale)))
            nh = max(64, int(round(h * scale)))
            img.scale(nw, nh)

        if tint_rgb is not None:
            px = list(img.pixels[:])
            tr, tg, tb = tint_rgb
            for i in range(0, len(px), 4):
                px[i] = min(1.0, px[i] * tr)
                px[i + 1] = min(1.0, px[i + 1] * tg)
                px[i + 2] = min(1.0, px[i + 2] * tb)
            img.pixels[:] = px

        out_jpg = os.path.join(TMP_TEX_DIR, f"{tag}_{idx}.jpg")
        img.save_render(filepath=out_jpg, scene=scene)
        new_img = bpy.data.images.load(out_jpg, check_existing=False)
        new_img.colorspace_settings.name = img.colorspace_settings.name
        new_img.pack()

        for mat in bpy.data.materials:
            if not mat.use_nodes or not mat.node_tree:
                continue
            for node in mat.node_tree.nodes:
                if node.type == 'TEX_IMAGE' and node.image == img:
                    node.image = new_img


def push_actions_to_nla(arm, action_map):
    """action_map: list of (export_name, bpy.types.Action). Clears old NLA & pushes cleanly."""
    if not arm.animation_data:
        arm.animation_data_create()
    arm.animation_data.action = None
    for tr in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(tr)

    # Copy with temp prefix, purge all others, then rename cleanly without .001
    kept_actions = []
    for export_name, act in action_map:
        act_copy = act.copy()
        act_copy.name = f"__TMP_{export_name}"
        kept_actions.append((export_name, act_copy))

    kept_set = {a for _, a in kept_actions}
    for act in list(bpy.data.actions):
        if act not in kept_set:
            bpy.data.actions.remove(act, do_unlink=True)

    for export_name, act_copy in kept_actions:
        act_copy.name = export_name
        tr = arm.animation_data.nla_tracks.new()
        tr.name = export_name
        start_f = int(round(act_copy.frame_range[0]))
        strip = tr.strips.new(export_name, start_f, act_copy)
        strip.action = act_copy


def export_glb(filepath):
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format='GLB',
        export_yup=True,
        export_apply=False,
        export_animations=True,
        export_nla_strips=True,
        export_def_bones=False,
        export_skins=True,
        export_image_format='JPEG',
        export_jpeg_quality=82,
    )
    sz_kb = os.path.getsize(filepath) / 1024.0
    print(f"[EXPORT] {os.path.basename(filepath)}: {sz_kb:.1f} KB")


def create_simple_pose_action(arm, name, pose_fn, frames=24):
    """Create a smooth cyclic or one-shot keyframed action on arm."""
    act = bpy.data.actions.new(name=name)
    arm.animation_data_create()
    arm.animation_data.action = act
    clear_pose_to_rest(arm)
    arm.animation_data.action = act
    for f in range(0, frames + 1, 4):
        bpy.context.scene.frame_set(f)
        t = f / float(frames)
        pose_fn(arm, t)
        for pb in arm.pose.bones:
            if pb.rotation_mode == 'QUATERNION':
                pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
            else:
                pb.keyframe_insert(data_path="rotation_euler", frame=f)
            pb.keyframe_insert(data_path="location", frame=f)
    arm.animation_data.action = None
    return act


# -------------------------------------------------------------------------
# 1 & 2. Soldier -> char_player.glb & char_ally.glb
# -------------------------------------------------------------------------
def build_soldier_variant(out_name, height, tint_rgb, visor_color, extra_anim_name):
    reset_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(DL_DIR, "Soldier.glb"))
    if "Icosphere" in bpy.data.objects:
        bpy.data.objects.remove(bpy.data.objects["Icosphere"], do_unlink=True)

    arm = bpy.data.objects["Character"]
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    body_mesh = bpy.data.objects["vanguard_Mesh"]
    decimate_mesh(body_mesh, 6200)

    actions = list(bpy.data.actions)
    orient_and_scale_rig(arm, meshes, -math.pi / 2.0, height, actions)

    # Tint visor
    visor_mat = bpy.data.materials.get("Vanguard_VisorMat")
    if visor_mat and visor_mat.use_nodes:
        bsdf = next((n for n in visor_mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (*visor_color, 1.0)
            bsdf.inputs["Emission Color"].default_value = (*visor_color, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 0.8

    optimize_images_to_jpeg512(tint_rgb=tint_rgb, tag=out_name.replace(".glb", ""))

    # Build extra animation (Melee or Fire) using existing bones (QUATERNION)
    def pose_melee(a, t):
        s = math.sin(t * math.pi)
        for bname, ang in [
            ("mixamorig:Spine1", (0.15 * s, 0.0, -0.45 * s)),
            ("mixamorig:RightArm", (-1.1 * s, 0.0, 0.5 * s)),
            ("mixamorig:RightForeArm", (-0.6 * s, 0.0, 0.0)),
        ]:
            pb = a.pose.bones.get(bname)
            if pb:
                pb.rotation_mode = 'QUATERNION'
                pb.rotation_quaternion = Euler(ang, 'XYZ').to_quaternion()

    def pose_fire(a, t):
        recoil = math.sin(t * math.pi * 2.0) * 0.08
        for bname, ang in [
            ("mixamorig:Spine1", (0.08 + recoil, 0.0, -0.15)),
            ("mixamorig:RightArm", (-0.95 + recoil, 0.0, 0.25)),
            ("mixamorig:LeftArm", (-0.85 + recoil, 0.0, -0.35)),
        ]:
            pb = a.pose.bones.get(bname)
            if pb:
                pb.rotation_mode = 'QUATERNION'
                pb.rotation_quaternion = Euler(ang, 'XYZ').to_quaternion()

    extra_act = create_simple_pose_action(
        arm, extra_anim_name, pose_melee if extra_anim_name == "Melee" else pose_fire, frames=20
    )

    action_map = [
        ("Idle", bpy.data.actions["Idle"]),
        ("Walk", bpy.data.actions["Walk"]),
        ("Run", bpy.data.actions["Run"]),
        (extra_anim_name, extra_act),
    ]
    push_actions_to_nla(arm, action_map)
    export_glb(os.path.join(OUT_DIR, out_name))


# -------------------------------------------------------------------------
# 3. Male City Zombie -> zombie_walker.glb
# -------------------------------------------------------------------------
def build_zombie_walker():
    reset_scene()
    mc_dir = os.path.join(DL_DIR, "male_city_zombie")
    bpy.ops.import_scene.fbx(filepath=os.path.join(mc_dir, "InfectedCityMan.fbx"))
    arms, meshes = get_armature_and_meshes()
    arm = arms[0]
    mesh = meshes[0]

    # Rename CityDeadOutfit: -> mixamorig:
    for b in arm.data.bones:
        if b.name.startswith("CityDeadOutfit:"):
            b.name = b.name.replace("CityDeadOutfit:", "mixamorig:", 1)
    for vg in mesh.vertex_groups:
        if vg.name.startswith("CityDeadOutfit:"):
            vg.name = vg.name.replace("CityDeadOutfit:", "mixamorig:", 1)

    # Import animations
    anim_files = [
        ("Walk", "Zombie Walk.fbx"),
        ("Attack", "Zombie Attack.fbx"),
        ("Hit", "Zombie Reaction Hit.fbx"),
        ("Death", "Zombie Dying.fbx"),
    ]
    loaded_actions = []
    for anim_name, fname in anim_files:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=os.path.join(mc_dir, fname))
        new_objs = set(bpy.data.objects) - before
        src_arm = next(o for o in new_objs if o.type == 'ARMATURE')
        act = src_arm.animation_data.action.copy()
        act.name = anim_name
        loaded_actions.append((anim_name, act))
        for o in new_objs:
            bpy.data.objects.remove(o, do_unlink=True)

    # Hook up PBR textures
    tex_sets = {
        "City_Infected_Man_Body1": (
            "InfectedCityMan_City_Infected_Man_Body1_BaseColor.png",
            "InfectedCityMan_City_Infected_Man_Body1_Normal.png",
            "InfectedCityMan_City_Infected_Man_Body1_OcclusionRoughnessMetallic.png",
        ),
        "City_Man_Infected_Outfit1": (
            "InfectedCityMan_City_Man_Infected_Outfit1_BaseColor.png",
            "InfectedCityMan_City_Man_Infected_Outfit1_Normal.png",
            "InfectedCityMan_City_Man_Infected_Outfit1_OcclusionRoughnessMetallic.png",
        ),
    }
    for mat_name, (bc, nm, orm) in tex_sets.items():
        mat = bpy.data.materials.get(mat_name)
        if not mat:
            continue
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        tex_bc = nt.nodes.new("ShaderNodeTexImage")
        tex_bc.image = bpy.data.images.load(os.path.join(mc_dir, bc))
        nt.links.new(tex_bc.outputs["Color"], bsdf.inputs["Base Color"])

        tex_nm = nt.nodes.new("ShaderNodeTexImage")
        tex_nm.image = bpy.data.images.load(os.path.join(mc_dir, nm))
        tex_nm.image.colorspace_settings.name = 'Non-Color'
        nrm_node = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tex_nm.outputs["Color"], nrm_node.inputs["Color"])
        nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])

        tex_orm = nt.nodes.new("ShaderNodeTexImage")
        tex_orm.image = bpy.data.images.load(os.path.join(mc_dir, orm))
        tex_orm.image.colorspace_settings.name = 'Non-Color'
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(tex_orm.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    decimate_mesh(mesh, 6500)
    orient_and_scale_rig(arm, meshes, math.pi / 2.0, 1.78, [a for _, a in loaded_actions])
    optimize_images_to_jpeg512(tint_rgb=None, tag="zombie_walker")
    push_actions_to_nla(arm, loaded_actions)
    export_glb(os.path.join(OUT_DIR, "zombie_walker.glb"))


# -------------------------------------------------------------------------
# 4. new_thin_zombie.blend -> zombie_runner.glb
# -------------------------------------------------------------------------
def attach_basecolor_texture(mat, img_path, roughness=0.75):
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(img_path)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])


def build_zombie_runner():
    bpy.ops.wm.open_mainfile(filepath=os.path.join(DL_DIR, "new_thin_zom", "new_thin_zombie.blend"))
    arms, meshes = get_armature_and_meshes()
    arm = arms[0]

    # Remove any extra non-mesh/non-armature clutter
    for o in list(bpy.data.objects):
        if o.type not in ('ARMATURE', 'MESH'):
            bpy.data.objects.remove(o, do_unlink=True)

    tex_path = os.path.join(DL_DIR, "new_thin_zom", "new_thin_zombie.png")
    for mat in bpy.data.materials:
        attach_basecolor_texture(mat, tex_path, roughness=0.72)

    action_map = [
        ("Run", bpy.data.actions["run"]),
        ("Walk", bpy.data.actions["walk"]),
        ("Attack", bpy.data.actions["attack1_l"]),
        ("Hit", bpy.data.actions["hurt"]),
        ("Death", bpy.data.actions["dead1"]),
    ]
    orient_and_scale_rig(arm, meshes, math.pi / 2.0, 1.72, [a for _, a in action_map])
    optimize_images_to_jpeg512(tint_rgb=(1.05, 0.85, 0.85), tag="zombie_runner")
    push_actions_to_nla(arm, action_map)
    export_glb(os.path.join(OUT_DIR, "zombie_runner.glb"))


# -------------------------------------------------------------------------
# 5 & 6. hazmat.blend -> zombie_spitter.glb & zombie_bloater.glb
# -------------------------------------------------------------------------
def create_death_action_from_hazmat(arm):
    """Build a smooth 24-frame backward fall death animation on metarig."""
    def pose_death(a, t):
        s = math.sin(min(1.0, t) * math.pi * 0.5)
        pb = a.pose.bones.get("spine")
        if pb:
            pb.rotation_mode = 'XYZ'
            pb.rotation_euler = (1.35 * s, 0.0, 0.0)
            pb.location = (0.0, 0.45 * s, -0.78 * s)
        for bname, ang in [
            ("upper_arm.L", (-0.6 * s, 0.0, -0.4 * s)),
            ("upper_arm.R", (-0.6 * s, 0.0, 0.4 * s)),
            ("thigh.L", (-0.3 * s, 0.0, 0.0)),
            ("thigh.R", (-0.2 * s, 0.0, 0.0)),
        ]:
            b = a.pose.bones.get(bname)
            if b:
                b.rotation_mode = 'XYZ'
                b.rotation_euler = ang
    return create_simple_pose_action(arm, "Death", pose_death, frames=24)


def add_emissive_organ_spheres(mesh_obj, arm, bone_name, spheres, color, strength, mat_name):
    """Add sculpted emissive sacs/blisters to mesh_obj and weight them to bone_name."""
    mat = bpy.data.materials.new(name=mat_name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    bsdf.inputs["Roughness"].default_value = 0.25

    mesh_obj.data.materials.append(mat)
    mat_idx = len(mesh_obj.data.materials) - 1

    vg = mesh_obj.vertex_groups.get(bone_name)
    if not vg:
        vg = mesh_obj.vertex_groups.new(name=bone_name)

    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    old_vert_count = len(bm.verts)
    for center, rad in spheres:
        ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=rad)
        for v in ret["verts"]:
            v.co += Vector(center)
            for f in v.link_faces:
                f.material_index = mat_idx
                f.smooth = True
    bm.to_mesh(mesh_obj.data)
    bm.free()
    mesh_obj.data.update()

    new_indices = list(range(old_vert_count, len(mesh_obj.data.vertices)))
    vg.add(new_indices, 1.0, 'REPLACE')


def build_hazmat_variant(role):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(DL_DIR, "hazmat.blend"))
    arms, meshes = get_armature_and_meshes()
    arm = arms[0]
    mesh = meshes[0]

    # Remove missing external normal map if broken
    for mat in bpy.data.materials:
        if mat.use_nodes:
            for n in list(mat.node_tree.nodes):
                if n.type == 'TEX_IMAGE' and n.image and "Plastic009" in n.image.name:
                    mat.node_tree.nodes.remove(n)

    if role == "spitter":
        # Green glowing toxic acid sac on throat/chest + toxic green suit tint
        add_emissive_organ_spheres(
            mesh, arm, "spine.003",
            [((0.0, -0.14, 1.38), 0.08), ((0.05, -0.12, 1.32), 0.05), ((-0.05, -0.12, 1.32), 0.05)],
            color=(0.15, 1.0, 0.22), strength=1.8, mat_name="ToxicAcidMat"
        )
        walk_src = bpy.data.actions["zombie_forward"]
        target_h = 1.76
        tint = (0.65, 1.15, 0.60)
        out_name = "zombie_spitter.glb"
    else:
        # Bloater: swell torso/hips radially + glowing amber-green gas blisters
        for v in mesh.data.vertices:
            z = v.co.z
            if 0.65 < z < 1.55:
                w = math.sin(min(1.0, max(0.0, (z - 0.65) / 0.90)) * math.pi)
                v.co.x *= 1.0 + 0.55 * w
                v.co.y *= 1.0 + 0.65 * w
        mesh.data.update()
        add_emissive_organ_spheres(
            mesh, arm, "spine.002",
            [
                ((0.0, -0.24, 1.05), 0.09),
                ((0.18, -0.18, 1.18), 0.07),
                ((-0.19, -0.16, 1.12), 0.08),
                ((0.14, 0.18, 1.22), 0.07),
                ((-0.15, 0.16, 1.08), 0.07),
            ],
            color=(0.85, 0.95, 0.12), strength=1.8, mat_name="BloaterGasMat"
        )
        walk_src = bpy.data.actions["zombie_waddle"]
        target_h = 1.90
        tint = (1.10, 0.92, 0.55)
        out_name = "zombie_bloater.glb"

    death_act = create_death_action_from_hazmat(arm)
    action_map = [
        ("Walk", walk_src),
        ("Attack", bpy.data.actions["zombie_fight"]),
        ("Hit", bpy.data.actions["zombie_pain"]),
        ("Death", death_act),
    ]
    orient_and_scale_rig(arm, meshes, math.pi / 2.0, target_h, [a for _, a in action_map])
    optimize_images_to_jpeg512(tint_rgb=tint, tag=out_name.replace(".glb", ""))
    push_actions_to_nla(arm, action_map)
    export_glb(os.path.join(OUT_DIR, out_name))


# -------------------------------------------------------------------------
# 7. Zombie.blend -> zombie_brute.glb (2.25m, auto-rigged 18-bone Armature)
# -------------------------------------------------------------------------
def build_zombie_brute():
    bpy.ops.wm.open_mainfile(filepath=os.path.join(DL_DIR, "zombie", "Zombie.blend"))
    for o in list(bpy.data.objects):
        if o.type != 'MESH':
            bpy.data.objects.remove(o, do_unlink=True)

    mesh = [o for o in bpy.data.objects if o.type == 'MESH'][0]

    tex_path = os.path.join(DL_DIR, "zombie", "Zombie.png")
    for mat in bpy.data.materials:
        attach_basecolor_texture(mat, tex_path, roughness=0.78)

    # Apply existing transforms, orient +X (+90 deg Z), scale to 2.25m, feet Z=0
    bpy.ops.object.select_all(action='DESELECT')
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    mesh.rotation_mode = 'XYZ'
    mesh.rotation_euler.z = math.pi / 2.0
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

    mins, maxs = world_mesh_bbox([mesh])
    s = 2.25 / (maxs.z - mins.z)
    mesh.scale = (s * 1.15, s * 1.28, s)  # Hulking broad-shouldered proportions!
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    mins, maxs = world_mesh_bbox([mesh])
    mesh.location.x -= 0.5 * (mins.x + maxs.x)
    mesh.location.y -= 0.5 * (mins.y + maxs.y)
    mesh.location.z -= mins.z
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

    # Broaden upper torso/shoulders slightly more
    for v in mesh.data.vertices:
        if 1.35 < v.co.z < 1.95:
            w = math.sin(min(1.0, max(0.0, (v.co.z - 1.35) / 0.60)) * math.pi)
            v.co.y *= 1.0 + 0.18 * w
    mesh.data.update()

    # Build 18-bone humanoid Armature (facing +X, Y=left/right, Z=up)
    arm_data = bpy.data.armatures.new("BruteArmature")
    arm = bpy.data.objects.new("BruteArmature", arm_data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')

    eb = arm_data.edit_bones
    def add_bone(name, head, tail, parent=None, connect=False):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent:
            b.parent = parent
            b.use_connect = connect
        return b

    pelvis = add_bone("Pelvis", (0.0, 0.0, 1.05), (0.0, 0.0, 1.25))
    spine = add_bone("Spine", (0.0, 0.0, 1.25), (0.0, 0.0, 1.52), pelvis, True)
    chest = add_bone("Chest", (0.0, 0.0, 1.52), (0.0, 0.0, 1.82), spine, True)
    neck = add_bone("Neck", (0.0, 0.0, 1.82), (0.0, 0.0, 1.96), chest, True)
    head = add_bone("Head", (0.0, 0.0, 1.96), (0.0, 0.0, 2.23), neck, True)

    for side, sy in [("L", 1.0), ("R", -1.0)]:
        u_arm = add_bone(f"UpperArm.{side}", (0.0, sy * 0.28, 1.76), (0.0, sy * 0.62, 1.72), chest, False)
        l_arm = add_bone(f"LowerArm.{side}", (0.0, sy * 0.62, 1.72), (0.05, sy * 0.92, 1.66), u_arm, True)
        add_bone(f"Hand.{side}", (0.05, sy * 0.92, 1.66), (0.08, sy * 1.08, 1.64), l_arm, True)

        thigh = add_bone(f"Thigh.{side}", (0.0, sy * 0.14, 1.05), (0.0, sy * 0.16, 0.56), pelvis, False)
        shin = add_bone(f"Shin.{side}", (0.0, sy * 0.16, 0.56), (0.0, sy * 0.16, 0.10), thigh, True)
        add_bone(f"Foot.{side}", (0.0, sy * 0.16, 0.10), (0.18, sy * 0.16, 0.04), shin, True)

    bpy.ops.object.mode_set(mode='OBJECT')

    # Parent mesh to armature with automatic weights
    bpy.ops.object.select_all(action='DESELECT')
    mesh.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')

    # Keyframe heavy brute Walk, Attack, Hit, Death
    def pose_walk(a, t):
        ang = t * math.pi * 2.0
        s = math.sin(ang)
        c = math.cos(ang)
        a.pose.bones["Pelvis"].location = (0.0, 0.0, 0.04 * abs(c))
        a.pose.bones["Chest"].rotation_mode = 'XYZ'
        a.pose.bones["Chest"].rotation_euler = (0.0, 0.12, 0.12 * s)
        for side, sign in [("L", 1.0), ("R", -1.0)]:
            a.pose.bones[f"Thigh.{side}"].rotation_mode = 'XYZ'
            a.pose.bones[f"Thigh.{side}"].rotation_euler = (0.0, 0.42 * s * sign, 0.0)
            a.pose.bones[f"Shin.{side}"].rotation_mode = 'XYZ'
            a.pose.bones[f"Shin.{side}"].rotation_euler = (0.0, max(0.0, -0.45 * s * sign), 0.0)
            a.pose.bones[f"UpperArm.{side}"].rotation_mode = 'XYZ'
            a.pose.bones[f"UpperArm.{side}"].rotation_euler = (0.0, -0.35 * s * sign, 0.85 * sign)
            a.pose.bones[f"LowerArm.{side}"].rotation_mode = 'XYZ'
            a.pose.bones[f"LowerArm.{side}"].rotation_euler = (0.0, -0.45, 0.0)

    def pose_attack(a, t):
        s = math.sin(t * math.pi)
        a.pose.bones["Chest"].rotation_mode = 'XYZ'
        a.pose.bones["Chest"].rotation_euler = (0.0, 0.35 * s, 0.0)
        for side, sign in [("L", 1.0), ("R", -1.0)]:
            a.pose.bones[f"UpperArm.{side}"].rotation_mode = 'XYZ'
            a.pose.bones[f"UpperArm.{side}"].rotation_euler = (0.0, -1.2 * s, 0.35 * sign)
            a.pose.bones[f"LowerArm.{side}"].rotation_mode = 'XYZ'
            a.pose.bones[f"LowerArm.{side}"].rotation_euler = (0.0, -0.3, 0.0)

    def pose_hit(a, t):
        s = math.sin(t * math.pi)
        a.pose.bones["Chest"].rotation_mode = 'XYZ'
        a.pose.bones["Chest"].rotation_euler = (0.0, -0.35 * s, 0.18 * s)
        a.pose.bones["Head"].rotation_mode = 'XYZ'
        a.pose.bones["Head"].rotation_euler = (0.0, -0.3 * s, 0.0)

    def pose_death(a, t):
        s = math.sin(min(1.0, t) * math.pi * 0.5)
        a.pose.bones["Pelvis"].rotation_mode = 'XYZ'
        a.pose.bones["Pelvis"].rotation_euler = (0.0, -1.42 * s, 0.0)
        a.pose.bones["Pelvis"].location = (-0.95 * s, 0.0, -0.92 * s)

    action_map = [
        ("Walk", create_simple_pose_action(arm, "Walk", pose_walk, 28)),
        ("Attack", create_simple_pose_action(arm, "Attack", pose_attack, 24)),
        ("Hit", create_simple_pose_action(arm, "Hit", pose_hit, 16)),
        ("Death", create_simple_pose_action(arm, "Death", pose_death, 24)),
    ]
    optimize_images_to_jpeg512(tint_rgb=(0.75, 0.68, 0.72), tag="zombie_brute")
    push_actions_to_nla(arm, action_map)
    export_glb(os.path.join(OUT_DIR, "zombie_brute.glb"))


# -------------------------------------------------------------------------
# 8. Cycles Studio Preview Render (preview_real_3d_chars.png)
# -------------------------------------------------------------------------
def render_preview():
    reset_scene()
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 720
    scene.render.image_settings.file_format = 'PNG'

    # Dark #0E141E studio background
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.055, 0.078, 0.118, 1.0)  # ~#0E141E linear
        bg.inputs["Strength"].default_value = 0.7

    # Studio floor
    bpy.ops.mesh.primitive_plane_add(size=30.0, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    fmat = bpy.data.materials.new("StudioFloor")
    fmat.use_nodes = True
    fbsdf = next(n for n in fmat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    fbsdf.inputs["Base Color"].default_value = (0.018, 0.025, 0.042, 1.0)
    fbsdf.inputs["Roughness"].default_value = 0.65
    floor.data.materials.append(fmat)

    # Import all 7 GLBs side-by-side along Y, facing +X
    order = [
        "char_player.glb",
        "char_ally.glb",
        "zombie_walker.glb",
        "zombie_runner.glb",
        "zombie_brute.glb",
        "zombie_spitter.glb",
        "zombie_bloater.glb",
    ]
    spacing = 1.45
    start_y = -0.5 * (len(order) - 1) * spacing

    for i, fname in enumerate(order):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fname))
        new_objs = set(bpy.data.objects) - before
        roots = [o for o in new_objs if o.parent is None]
        for r in roots:
            r.location.y += start_y + i * spacing
        # Set Walk/Run or Idle frame 12 for dynamic pose
        for o in new_objs:
            if o.type == 'ARMATURE' and o.animation_data:
                o.animation_data.use_nla = False
                chosen = None
                for pref in ("Walk", "Run", "Idle"):
                    for tr in o.animation_data.nla_tracks:
                        if tr.name == pref and tr.strips:
                            chosen = tr.strips[0].action
                            break
                    if chosen:
                        break
                if not chosen and o.animation_data.nla_tracks:
                    tr = o.animation_data.nla_tracks[0]
                    if tr.strips:
                        chosen = tr.strips[0].action
                if chosen:
                    o.animation_data.action = chosen
        bpy.context.scene.frame_set(12)

    # Studio 3-point lighting
    def add_light(name, ltype, loc, rot, energy, color=(1, 1, 1), size=3.0):
        ld = bpy.data.lights.new(name=name, type=ltype)
        ld.energy = energy
        ld.color = color
        if ltype == 'AREA':
            ld.size = size
        lo = bpy.data.objects.new(name, ld)
        bpy.context.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = rot

    add_light("KeyLight", 'AREA', (6.0, -4.0, 5.5), (math.radians(55), 0, math.radians(50)), 800.0, (1.0, 0.96, 0.90), 4.0)
    add_light("FillLight", 'AREA', (5.0, 5.0, 3.5), (math.radians(65), 0, math.radians(130)), 350.0, (0.75, 0.85, 1.0), 5.0)
    add_light("RimLight", 'AREA', (-5.0, 0.0, 4.5), (math.radians(-60), 0, math.radians(-90)), 600.0, (0.85, 0.95, 1.0), 4.0)

    # 3/4 Front Camera looking toward +X characters
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 38.0
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (10.5, -6.2, 2.55)
    direction = Vector((0.0, 0.0, 1.05)) - cam.location
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.camera = cam

    out_png = os.path.join(ROOT_DIR, "preview_real_3d_chars.png")
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered {out_png}")


def main():
    build_soldier_variant("char_player.glb", 1.82, None, (0.2, 0.75, 1.0), "Melee")
    build_soldier_variant("char_ally.glb", 1.80, (0.92, 1.02, 0.62), (1.0, 0.65, 0.15), "Fire")
    build_zombie_walker()
    build_zombie_runner()
    build_hazmat_variant("spitter")
    build_hazmat_variant("bloater")
    build_zombie_brute()
    render_preview()


if __name__ == "__main__":
    main()
