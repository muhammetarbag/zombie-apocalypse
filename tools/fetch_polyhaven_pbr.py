#!/usr/bin/env python3
"""
Fetch CC0 1K PBR textures and photogrammetry/studio 3D models from Poly Haven API,
normalize models in Blender 5.3.0 to metric scale with bottom-center pivot (Y=0 in glTF),
downscale embedded textures to max 512px JPEG (q=82), export WebGL2-friendly .glb files,
write CREDITS.txt, and render preview_pbr_props.png via Cycles CPU.
"""

from __future__ import annotations

import json
import math
import os
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEX_DIR = ROOT / "assets" / "textures"
MODEL_DIR = ROOT / "assets" / "models" / "pbr"
CACHE_DIR = ROOT / ".cache_polyhaven"
CREDITS_PATH = MODEL_DIR / "CREDITS.txt"
PREVIEW_PATH = ROOT / "preview_pbr_props.png"

USER_AGENT = "ZombieApocalypse-PolyHaven-Fetcher/1.0"

TEXTURE_SPECS = [
    {"out": "pbr_asphalt", "id": "asphalt_05", "desc": "Scanned Asphalt Surface"},
    {"out": "pbr_concrete", "id": "dirty_concrete", "desc": "Weathered Dirty Concrete"},
    {"out": "pbr_wood", "id": "weathered_brown_planks", "desc": "Weathered Brown Wood Planks"},
    {"out": "pbr_metal", "id": "rust_coarse_01", "desc": "Coarse Rusted Metal"},
]

MODEL_SPECS = [
    {"out": "pbr_barrel_stove.glb", "id": "barrel_stove", "axis": "Z", "target": 0.95, "desc": "Hideout burn barrel stove"},
    {"out": "pbr_barrel.glb", "id": "barrel_03", "axis": "Z", "target": 0.90, "desc": "Rusted steel oil drum"},
    {"out": "pbr_ammo_box.glb", "id": "ammo_box", "axis": "MAX_XY", "target": 0.55, "desc": "Military ammo crate"},
    {"out": "pbr_medical_box.glb", "id": "medical_box", "axis": "MAX_XY", "target": 0.48, "desc": "Hideout medkit box"},
    {"out": "pbr_jerrycan.glb", "id": "metal_jerrycan", "axis": "Z", "target": 0.48, "desc": "Metal fuel jerrycan"},
    {"out": "pbr_storage_cart.glb", "id": "industrial_storage_cart", "axis": "MAX_XY", "target": 1.25, "desc": "Industrial storage cart"},
    {"out": "pbr_road_barrier.glb", "id": "concrete_road_barrier", "axis": "MAX_XY", "target": 2.20, "desc": "Concrete Jersey road barrier"},
    {"out": "pbr_covered_car.glb", "id": "covered_car", "axis": "MAX_XY", "target": 4.30, "desc": "Abandoned tarp-covered car"},
    {"out": "pbr_dead_tree.glb", "id": "dead_tree_trunk", "axis": "MAX_XY", "target": 3.80, "desc": "Photogrammetry dead tree trunk"},
    {"out": "pbr_cement_bags.glb", "id": "compost_bags", "axis": "MAX_XY", "target": 0.90, "desc": "Stacked cement/sandbags"},
]

MAX_TEX_TOTAL_BYTES = 6 * 1024 * 1024
MAX_GLB_BYTES = int(1.2 * 1024 * 1024)
MAX_MODELS_TOTAL_BYTES = 9 * 1024 * 1024


def fetch_json(url: str) -> dict:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def download_file(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 0:
        return
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=60) as resp, open(dest, "wb") as f:
        shutil.copyfileobj(resp, f)


def process_textures() -> list[Path]:
    from PIL import Image

    TEX_DIR.mkdir(parents=True, exist_ok=True)
    raw_dir = CACHE_DIR / "textures"
    raw_dir.mkdir(parents=True, exist_ok=True)

    outputs: list[Path] = []
    raw_maps: list[tuple[dict, Path, Path, Path]] = []

    for spec in TEXTURE_SPECS:
        tid = spec["id"]
        print(f"[TEX] Fetching metadata for {tid}...")
        files_meta = fetch_json(f"https://api.polyhaven.com/files/{tid}")

        alb_url = files_meta["Diffuse"]["1k"]["jpg"]["url"]
        nor_url = files_meta["nor_gl"]["1k"]["png"]["url"]
        rgh_url = files_meta["Rough"]["1k"]["jpg"]["url"]

        alb_raw = raw_dir / f"{tid}_albedo.jpg"
        nor_raw = raw_dir / f"{tid}_normal.png"
        rgh_raw = raw_dir / f"{tid}_roughness.jpg"

        download_file(alb_url, alb_raw)
        download_file(nor_url, nor_raw)
        download_file(rgh_url, rgh_raw)
        raw_maps.append((spec, alb_raw, nor_raw, rgh_raw))

    def encode_all(size_jpg: int, size_png: int) -> list[Path]:
        out_files: list[Path] = []
        for spec, alb_raw, nor_raw, rgh_raw in raw_maps:
            prefix = spec["out"]
            alb_out = TEX_DIR / f"{prefix}_albedo.jpg"
            nor_out = TEX_DIR / f"{prefix}_normal.png"
            rgh_out = TEX_DIR / f"{prefix}_roughness.jpg"

            with Image.open(alb_raw) as im:
                im = im.convert("RGB")
                if im.size != (size_jpg, size_jpg):
                    im = im.resize((size_jpg, size_jpg), Image.Resampling.LANCZOS)
                im.save(alb_out, format="JPEG", quality=85, optimize=True)

            with Image.open(nor_raw) as im:
                im = im.convert("RGB")
                if im.size != (size_png, size_png):
                    im = im.resize((size_png, size_png), Image.Resampling.LANCZOS)
                im.save(nor_out, format="PNG", optimize=True)

            with Image.open(rgh_raw) as im:
                im = im.convert("L")
                if im.size != (size_jpg, size_jpg):
                    im = im.resize((size_jpg, size_jpg), Image.Resampling.LANCZOS)
                im.save(rgh_out, format="JPEG", quality=85, optimize=True)

            out_files.extend([alb_out, nor_out, rgh_out])
        return out_files

    # Try 1024x1024 first; if total > 6 MB, downscale normal PNGs to 512x512, then all to 512x512 if needed.
    outputs = encode_all(1024, 1024)
    total = sum(p.stat().st_size for p in outputs)
    if total > MAX_TEX_TOTAL_BYTES:
        print(f"[TEX] 1024x1024 total {total / (1024*1024):.2f} MB > 6 MB; resizing normal PNGs to 512x512...")
        outputs = encode_all(1024, 512)
        total = sum(p.stat().st_size for p in outputs)
    if total > MAX_TEX_TOTAL_BYTES:
        print(f"[TEX] Mixed total {total / (1024*1024):.2f} MB > 6 MB; resizing all to 512x512...")
        outputs = encode_all(512, 512)
        total = sum(p.stat().st_size for p in outputs)

    print(f"[TEX] 12 texture files ready, total = {total / (1024*1024):.2f} MB")
    return outputs


def download_models() -> list[tuple[dict, Path]]:
    models_raw_dir = CACHE_DIR / "models"
    models_raw_dir.mkdir(parents=True, exist_ok=True)
    downloaded: list[tuple[dict, Path]] = []

    for spec in MODEL_SPECS:
        mid = spec["id"]
        print(f"[MOD] Fetching metadata for {mid}...")
        files_meta = fetch_json(f"https://api.polyhaven.com/files/{mid}")
        gltf_info = files_meta["gltf"]["1k"]["gltf"]
        main_url = gltf_info["url"]
        main_name = Path(main_url).name

        mdir = models_raw_dir / mid
        mdir.mkdir(parents=True, exist_ok=True)
        main_path = mdir / main_name
        download_file(main_url, main_path)

        includes = gltf_info.get("include", {})
        for rel_path, inc_meta in includes.items():
            inc_url = inc_meta["url"]
            inc_dest = mdir / rel_path
            download_file(inc_url, inc_dest)

        downloaded.append((spec, main_path))
    return downloaded


def write_credits() -> None:
    MODEL_DIR.mkdir(parents=True, exist_ok=True)
    lines = [
        "Poly Haven CC0 1.0 Universal Assets — Credits",
        "License: CC0 1.0 Universal (Public Domain Dedication)",
        "https://creativecommons.org/publicdomain/zero/1.0/",
        "",
        "=== 3D Models (assets/models/pbr/) ===",
    ]
    for spec in MODEL_SPECS:
        mid = spec["id"]
        lines.append(
            f"- {spec['out']} <- Poly Haven ID: {mid} | https://polyhaven.com/a/{mid} | CC0 ({spec['desc']})"
        )
    lines.append("")
    lines.append("=== PBR Textures (assets/textures/) ===")
    for spec in TEXTURE_SPECS:
        tid = spec["id"]
        lines.append(
            f"- {spec['out']}_{{albedo.jpg,normal.png,roughness.jpg}} <- Poly Haven ID: {tid} | https://polyhaven.com/a/{tid} | CC0 ({spec['desc']})"
        )
    CREDITS_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"[CREDITS] Wrote {CREDITS_PATH}")


def blender_normalize_and_render() -> None:
    import bpy
    from mathutils import Vector

    MODEL_DIR.mkdir(parents=True, exist_ok=True)
    models_raw_dir = CACHE_DIR / "models"

    def scene_mesh_bbox() -> tuple[Vector, Vector]:
        depsgraph = bpy.context.evaluated_depsgraph_get()
        min_co = Vector((float("inf"), float("inf"), float("inf")))
        max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
        for obj in bpy.context.scene.objects:
            if obj.type != "MESH":
                continue
            eval_obj = obj.evaluated_get(depsgraph)
            mesh = eval_obj.to_mesh()
            for v in mesh.vertices:
                co = obj.matrix_world @ v.co
                min_co.x = min(min_co.x, co.x)
                min_co.y = min(min_co.y, co.y)
                min_co.z = min(min_co.z, co.z)
                max_co.x = max(max_co.x, co.x)
                max_co.y = max(max_co.y, co.y)
                max_co.z = max(max_co.z, co.z)
            eval_obj.to_mesh_clear()
        return min_co, max_co

    def downscale_images(max_dim: int = 512) -> None:
        for img in bpy.data.images:
            if img.name in ("Render Result", "Viewer Node"):
                continue
            w, h = img.size[0], img.size[1]
            if w == 0 or h == 0:
                continue
            if max(w, h) > max_dim:
                if w >= h:
                    nw = max_dim
                    nh = max(1, int(round(h * (max_dim / w))))
                else:
                    nh = max_dim
                    nw = max(1, int(round(w * (max_dim / h))))
                img.scale(nw, nh)
            img.pack()

    def apply_decimate_if_needed(ratio: float) -> None:
        for obj in bpy.context.scene.objects:
            if obj.type == "MESH" and len(obj.data.polygons) > 500:
                mod = obj.modifiers.new(name="DecimateOpt", type="DECIMATE")
                mod.ratio = ratio
                bpy.context.view_layer.objects.active = obj
                bpy.ops.object.modifier_apply(modifier=mod.name)

    for spec in MODEL_SPECS:
        mid = spec["id"]
        mdir = models_raw_dir / mid
        gltf_files = list(mdir.glob("*.gltf"))
        if not gltf_files:
            raise FileNotFoundError(f"Missing .gltf for {mid} in {mdir}")
        gltf_path = gltf_files[0]
        out_glb = MODEL_DIR / spec["out"]

        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(gltf_path))
        bpy.context.view_layer.update()

        min_co, max_co = scene_mesh_bbox()
        size = max_co - min_co
        if spec["axis"] == "Z":
            cur_dim = max(size.z, 1e-5)
        else:
            cur_dim = max(size.x, size.y, 1e-5)
        scale_factor = spec["target"] / cur_dim

        # Create root Empty at origin, parent all top-level objects
        top_objs = [o for o in bpy.context.scene.objects if o.parent is None]
        root = bpy.data.objects.new("PropRoot", None)
        bpy.context.scene.collection.objects.link(root)
        for o in top_objs:
            o.parent = root

        root.scale = (scale_factor, scale_factor, scale_factor)
        cx = (min_co.x + max_co.x) * 0.5 * scale_factor
        cy = (min_co.y + max_co.y) * 0.5 * scale_factor
        mz = min_co.z * scale_factor
        root.location = (-cx, -cy, -mz)
        bpy.context.view_layer.update()

        downscale_images(512)

        # Export GLB with embedded JPEG q=82
        bpy.ops.export_scene.gltf(
            filepath=str(out_glb),
            export_format="GLB",
            export_image_format="JPEG",
            export_image_quality=82,
            export_yup=True,
        )

        # If file exceeds 1.2 MB (or 900 KB target), apply progressive mesh decimation
        for dec_ratio in (0.65, 0.45, 0.30):
            if out_glb.stat().st_size <= 900 * 1024:
                break
            print(f"[MOD] {spec['out']} is {out_glb.stat().st_size // 1024} KB; decimating ({dec_ratio})...")
            apply_decimate_if_needed(dec_ratio)
            bpy.ops.export_scene.gltf(
                filepath=str(out_glb),
                export_format="GLB",
                export_image_format="JPEG",
                export_image_quality=82,
                export_yup=True,
            )

        sz_kb = out_glb.stat().st_size / 1024.0
        min_after, max_after = scene_mesh_bbox()
        dim_after = max_after - min_after
        print(
            f"[MOD] Exported {spec['out']}: {sz_kb:.1f} KB | "
            f"size=({dim_after.x:.2f}, {dim_after.y:.2f}, {dim_after.z:.2f})m | min_z={min_after.z:.4f}"
        )

    # Render contact sheet preview_pbr_props.png with CYCLES CPU (20 samples) on #0E141E
    render_preview_grid()


def render_preview_grid() -> None:
    import bpy
    from mathutils import Vector

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 720
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(PREVIEW_PATH)

    # Dark studio #0E141E world & floor
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    # #0E141E linear approx: (0.0044, 0.0075, 0.016)
    bg.inputs[0].default_value = (0.0044, 0.0075, 0.016, 1.0)
    bg.inputs[1].default_value = 0.8

    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = bpy.data.materials.new("StudioFloor")
    floor_mat.use_nodes = True
    bsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.0044, 0.0075, 0.016, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.75
    floor.data.materials.append(floor_mat)

    # 2x5 grid layout, normalize visual cell height/width for clear contact sheet
    cols = 5
    cell_x = 2.6
    cell_y = 2.8

    for idx, spec in enumerate(MODEL_SPECS):
        glb_path = MODEL_DIR / spec["out"]
        before_objs = set(bpy.context.scene.objects)
        bpy.ops.import_scene.gltf(filepath=str(glb_path))
        new_objs = [o for o in bpy.context.scene.objects if o not in before_objs]

        # Compute bounding box of imported prop
        depsgraph = bpy.context.evaluated_depsgraph_get()
        min_co = Vector((float("inf"), float("inf"), float("inf")))
        max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
        for obj in new_objs:
            if obj.type != "MESH":
                continue
            eval_obj = obj.evaluated_get(depsgraph)
            mesh = eval_obj.to_mesh()
            for v in mesh.vertices:
                co = obj.matrix_world @ v.co
                min_co.x = min(min_co.x, co.x)
                min_co.y = min(min_co.y, co.y)
                min_co.z = min(min_co.z, co.z)
                max_co.x = max(max_co.x, co.x)
                max_co.y = max(max_co.y, co.y)
                max_co.z = max(max_co.z, co.z)
            eval_obj.to_mesh_clear()

        size = max_co - min_co
        max_extent = max(size.x, size.y, size.z, 1e-5)
        fit_scale = 1.65 / max_extent

        row = idx // cols
        col = idx % cols
        gx = (col - (cols - 1) * 0.5) * cell_x
        gy = (0.5 - row) * cell_y

        holder = bpy.data.objects.new(f"Cell_{spec['id']}", None)
        bpy.context.scene.collection.objects.link(holder)
        for o in new_objs:
            if o.parent is None:
                o.parent = holder
        holder.scale = (fit_scale, fit_scale, fit_scale)
        holder.rotation_euler = (0.0, 0.0, math.radians(-28.0))
        holder.location = (gx, gy, 0.0)

    # Studio 3-point lighting
    def add_area_light(name: str, loc: tuple[float, float, float], rot_deg: tuple[float, float, float], energy: float, size: float, color=(1.0, 1.0, 1.0)) -> None:
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        lobj.location = loc
        lobj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        bpy.context.scene.collection.objects.link(lobj)

    add_area_light("KeyLight", (4.0, -7.0, 8.0), (42.0, 0.0, 25.0), 1600.0, 6.0, (1.0, 0.96, 0.90))
    add_area_light("FillLight", (-6.0, -5.0, 5.0), (55.0, 0.0, -40.0), 650.0, 7.0, (0.78, 0.88, 1.0))
    add_area_light("RimLight", (0.0, 7.0, 6.0), (-55.0, 0.0, 0.0), 900.0, 8.0, (0.85, 0.92, 1.0))

    # Camera looking at 2x5 grid
    cam_data = bpy.data.cameras.new("StudioCam")
    cam_data.lens = 36.0
    cam_obj = bpy.data.objects.new("StudioCam", cam_data)
    cam_obj.location = (0.0, -13.8, 7.8)
    cam_obj.rotation_euler = (math.radians(60.0), 0.0, 0.0)
    bpy.context.scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered {PREVIEW_PATH}")


def main() -> None:
    if "--blender-phase" in sys.argv:
        blender_normalize_and_render()
        return

    process_textures()
    download_models()
    write_credits()

    blender_bin = shutil.which("blender")
    if not blender_bin:
        raise RuntimeError("blender not found in PATH")

    cmd = [blender_bin, "--background", "--python", str(Path(__file__).resolve()), "--", "--blender-phase"]
    print("[BLENDER] Running:", " ".join(cmd))
    subprocess.run(cmd, check=True)


if __name__ == "__main__":
    main()
