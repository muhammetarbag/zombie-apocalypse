#!/usr/bin/env python3
"""Build clean 6-part articulated 2D cutout rigs for all 6 WTO zombies.

Extracts head, torso, arm_back, arm_front, leg_back, leg_front from the
high-res hand-drawn `assets/wto/zombie_<type>.png` artwork with rounded
joint overlaps and soft inpainting behind overlapping limbs so 60 FPS
skeletal/bendable walk & sprint animations have zero gaps or pop-scaling.
"""

from __future__ import annotations

import json
import math
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
WTO_DIR = ROOT / "assets" / "wto"
OUT_DIR = WTO_DIR / "rig"
SCRATCH_DIR = Path(
    "/home/muhammet/.gemini/antigravity-cli/brain/"
    "d24dce3c-9d3a-49b7-854b-85a472ad5654/scratch"
)


SPECS: dict[str, dict[str, Any]] = {
    "walker": {
        "pelvis": [174, 192],
        "neck": [152, 86],
        "shoulder_back": [134, 86],
        "elbow_back": [76, 96],
        "hand_back": [20, 106],
        "shoulder_front": [190, 96],
        "elbow_front": [146, 132],
        "hand_front": [84, 166],
        "hip_back": [158, 198],
        "knee_back": [140, 260],
        "ankle_back": [142, 326],
        "hip_front": [190, 200],
        "knee_front": [208, 264],
        "ankle_front": [260, 330],
        "foot_y": 350,
        "polys": {
            "head": [[112, 6], [186, 6], [186, 94], [134, 98], [110, 78]],
            "arm_back": [[0, 56], [142, 58], [140, 114], [0, 130]],
            "arm_front": [[52, 136], [182, 70], [212, 94], [144, 138], [94, 186], [50, 176]],
            "leg_back": [[96, 358], [116, 178], [186, 184], [176, 266], [166, 358]],
            "leg_front": [[170, 184], [224, 178], [284, 344], [238, 358], [188, 274]],
        },
        "torso_keep_poly": [[122, 66], [222, 66], [236, 198], [126, 192]],
        "inpaint_arm_front_on_torso": True,
        "joint_radius": 13,
    },
    "runner": {
        "pelvis": [128, 158],
        "neck": [62, 66],
        "shoulder_back": [56, 86],
        "elbow_back": [54, 126],
        "hand_back": [16, 118],
        "shoulder_front": [134, 62],
        "elbow_front": [176, 70],
        "hand_front": [206, 134],
        "hip_back": [112, 162],
        "knee_back": [66, 206],
        "ankle_back": [124, 246],
        "hip_front": [146, 166],
        "knee_front": [178, 216],
        "ankle_front": [242, 274],
        "foot_y": 288,
        "polys": {
            "head": [[10, 2], [76, 2], [82, 74], [24, 78]],
            "arm_back": [[0, 92], [62, 68], [76, 146], [0, 148]],
            "arm_front": [[120, 44], [180, 40], [230, 132], [194, 146], [154, 88]],
            "leg_back": [[46, 206], [90, 142], [144, 164], [148, 282], [96, 278]],
            "leg_front": [[122, 142], [176, 144], [261, 284], [222, 297], [156, 224]],
        },
        "torso_keep_poly": [[42, 42], [156, 40], [172, 158], [74, 154]],
        "inpaint_arm_front_on_torso": False,
        "joint_radius": 13,
    },
    "brute": {
        "pelvis": [146, 202],
        "neck": [96, 74],
        "shoulder_back": [74, 84],
        "elbow_back": [56, 140],
        "hand_back": [22, 166],
        "shoulder_front": [176, 78],
        "elbow_front": [232, 118],
        "hand_front": [256, 176],
        "hip_back": [116, 206],
        "knee_back": [104, 268],
        "ankle_back": [106, 326],
        "hip_front": [176, 204],
        "knee_front": [208, 262],
        "ankle_front": [254, 296],
        "foot_y": 348,
        "polys": {
            "head": [[54, 4], [128, 4], [126, 88], [52, 86]],
            "arm_back": [[0, 136], [62, 54], [92, 80], [84, 158], [36, 206], [0, 184]],
            "arm_front": [[152, 46], [220, 42], [285, 166], [254, 212], [198, 154], [150, 118]],
            "leg_back": [[68, 354], [74, 192], [154, 200], [150, 354]],
            "leg_front": [[144, 194], [220, 178], [282, 310], [242, 338], [172, 278]],
        },
        "torso_keep_poly": [[56, 38], [206, 38], [216, 198], [74, 200]],
        "inpaint_arm_front_on_torso": False,
        "joint_radius": 16,
    },
    "spitter": {
        "pelvis": [88, 200],
        "neck": [48, 76],
        "shoulder_back": [44, 92],
        "elbow_back": [30, 152],
        "hand_back": [14, 214],
        "shoulder_front": [108, 92],
        "elbow_front": [136, 136],
        "hand_front": [152, 202],
        "hip_back": [74, 202],
        "knee_back": [52, 260],
        "ankle_back": [48, 318],
        "hip_front": [104, 202],
        "knee_front": [112, 266],
        "ankle_front": [156, 326],
        "foot_y": 348,
        "polys": {
            "head": [[8, 2], [68, 2], [68, 86], [12, 86]],
            "arm_back": [[0, 176], [36, 74], [60, 88], [44, 218], [20, 248], [0, 236]],
            "arm_front": [[92, 76], [130, 74], [180, 208], [150, 236], [118, 152]],
            "leg_back": [[16, 348], [48, 190], [96, 198], [76, 348]],
            "leg_front": [[86, 194], [134, 186], [180, 342], [136, 356], [102, 278]],
        },
        "torso_keep_poly": [[26, 62], [128, 62], [134, 198], [44, 196]],
        "inpaint_arm_front_on_torso": False,
        "joint_radius": 11,
    },
    "bloater": {
        "pelvis": [144, 230],
        "neck": [118, 86],
        "shoulder_back": [82, 96],
        "elbow_back": [48, 150],
        "hand_back": [24, 212],
        "shoulder_front": [206, 94],
        "elbow_front": [238, 146],
        "hand_front": [260, 202],
        "hip_back": [108, 236],
        "knee_back": [100, 286],
        "ankle_back": [96, 336],
        "hip_front": [176, 232],
        "knee_front": [206, 276],
        "ankle_front": [228, 324],
        "foot_y": 352,
        "polys": {
            "head": [[80, 4], [156, 4], [158, 98], [80, 98]],
            "arm_back": [[0, 180], [62, 68], [104, 86], [72, 178], [38, 246], [0, 234]],
            "arm_front": [[186, 62], [244, 64], [287, 198], [256, 238], [218, 178], [192, 128]],
            "leg_back": [[54, 360], [66, 218], [156, 224], [138, 360]],
            "leg_front": [[146, 222], [224, 200], [260, 346], [208, 350], [166, 288]],
        },
        "torso_keep_poly": [[54, 48], [234, 48], [230, 252], [60, 252]],
        "inpaint_arm_front_on_torso": False,
        "joint_radius": 18,
    },
    "boss": {
        "pelvis": [172, 214],
        "neck": [126, 108],
        "shoulder_back": [102, 108],
        "elbow_back": [64, 166],
        "hand_back": [26, 214],
        "shoulder_front": [228, 104],
        "elbow_front": [280, 152],
        "hand_front": [298, 222],
        "hip_back": [132, 218],
        "knee_back": [112, 268],
        "ankle_back": [118, 316],
        "hip_front": [208, 216],
        "knee_front": [240, 272],
        "ankle_front": [280, 326],
        "foot_y": 352,
        "polys": {
            "head": [[84, 24], [160, 24], [164, 124], [84, 124]],
            "arm_back": [[0, 190], [80, 68], [124, 98], [94, 178], [58, 254], [0, 246]],
            "arm_front": [[206, 62], [276, 58], [342, 206], [304, 266], [266, 190], [226, 134]],
            "leg_back": [[62, 346], [90, 204], [176, 210], [160, 346]],
            "leg_front": [[178, 210], [250, 194], [316, 356], [264, 360], [208, 294]],
        },
        "torso_keep_poly": [[70, 18], [268, 18], [244, 234], [88, 228]],
        "inpaint_arm_front_on_torso": False,
        "joint_radius": 18,
    },
}


def poly_mask(size: tuple[int, int], pts: list[list[int]], feather: float = 0.0) -> np.ndarray:
    img = Image.new("L", size, 0)
    draw = ImageDraw.Draw(img)
    draw.polygon([tuple(p) for p in pts], fill=255)
    if feather > 0.0:
        img = img.filter(ImageFilter.GaussianBlur(radius=feather))
    return np.asarray(img, dtype=np.float32) / 255.0


def circle_mask(size: tuple[int, int], center: list[int], radius: float, feather: float = 2.0) -> np.ndarray:
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w]
    dist = np.hypot(xx - center[0], yy - center[1])
    if feather <= 0.01:
        return (dist <= radius).astype(np.float32)
    return np.clip((radius - dist) / feather + 0.5, 0.0, 1.0).astype(np.float32)


def diffuse_inpaint(rgb: np.ndarray, valid_mask: np.ndarray, fill_mask: np.ndarray, steps: int = 24) -> np.ndarray:
    """Fill holes in `fill_mask` by diffusing neighboring pixels from `valid_mask`."""
    out = rgb.astype(np.float32).copy()
    known = valid_mask.astype(bool).copy()
    target = fill_mask.astype(bool) & (~known)
    if not np.any(target):
        return rgb
    for _ in range(steps):
        if not np.any(target):
            break
        acc = np.zeros_like(out)
        wsum = np.zeros(known.shape, dtype=np.float32)
        for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)]:
            shifted_known = np.roll(np.roll(known, dy, axis=0), dx, axis=1)
            shifted_rgb = np.roll(np.roll(out, dy, axis=0), dx, axis=1)
            weight = 1.0 if (dy == 0 or dx == 0) else 0.7
            m = shifted_known.astype(np.float32) * weight
            acc += shifted_rgb * m[:, :, None]
            wsum += m
        fillable = target & (wsum > 0.01)
        if not np.any(fillable):
            break
        out[fillable] = acc[fillable] / wsum[fillable, None]
        known[fillable] = True
        target[fillable] = False
    return np.clip(out, 0, 255).astype(np.uint8)


def save_cropped_part(rgba: np.ndarray, out_path: Path, pad: int = 4) -> dict[str, Any]:
    alpha = rgba[:, :, 3]
    ys, xs = np.where(alpha > 8)
    h, w = alpha.shape
    if len(xs) == 0:
        crop = rgba[0:4, 0:4]
        x0, y0 = 0, 0
    else:
        x0 = max(0, int(xs.min()) - pad)
        y0 = max(0, int(ys.min()) - pad)
        x1 = min(w, int(xs.max()) + pad + 1)
        y1 = min(h, int(ys.max()) + pad + 1)
        crop = rgba[y0:y1, x0:x1]
    out_path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(crop, mode="RGBA").save(out_path, optimize=True)
    return {"ox": x0, "oy": y0, "w": int(crop.shape[1]), "h": int(crop.shape[0])}


def split_leg_at_knee(
    leg_alpha: np.ndarray,
    hip: list[int],
    knee: list[int],
    ankle: list[int],
    knee_radius: float,
) -> tuple[np.ndarray, np.ndarray]:
    """Split a leg alpha mask cleanly into thigh (hip->knee) and shin (knee->ankle)
    with a rounded circular knee overlap so bending never creates a gap."""
    h, w = leg_alpha.shape
    yy, xx = np.mgrid[0:h, 0:w]
    hx, hy = float(hip[0]), float(hip[1])
    kx, ky = float(knee[0]), float(knee[1])
    ax, ay = float(ankle[0]), float(ankle[1])

    # Axis vector from hip to ankle; split plane passes through knee perpendicular to local limb direction
    v1x, v1y = kx - hx, ky - hy
    v2x, v2y = ax - kx, ay - ky
    l1 = max(1.0, math.hypot(v1x, v1y))
    l2 = max(1.0, math.hypot(v2x, v2y))
    dx = v1x / l1 + v2x / l2
    dy = v1y / l1 + v2y / l2
    dl = max(1.0, math.hypot(dx, dy))
    dx /= dl
    dy /= dl

    # Signed distance along limb axis from knee: < 0 is thigh side, > 0 is shin side
    signed = (xx - kx) * dx + (yy - ky) * dy
    dist_knee = np.hypot(xx - kx, yy - ky)
    knee_cap = np.clip((knee_radius - dist_knee) / 2.0 + 0.5, 0.0, 1.0).astype(np.float32)

    thigh_half = np.clip((-signed) / 2.5 + 0.5, 0.0, 1.0).astype(np.float32)
    shin_half = np.clip((signed) / 2.5 + 0.5, 0.0, 1.0).astype(np.float32)

    thigh_alpha = np.clip(np.maximum(thigh_half, knee_cap), 0.0, 1.0) * leg_alpha
    shin_alpha = np.clip(np.maximum(shin_half, knee_cap), 0.0, 1.0) * leg_alpha
    return thigh_alpha, shin_alpha


def build_rig(name: str, spec: dict[str, Any]) -> dict[str, Any]:
    src = Image.open(WTO_DIR / f"zombie_{name}.png").convert("RGBA")
    arr = np.asarray(src, dtype=np.uint8)
    h, w = arr.shape[:2]
    src_alpha = arr[:, :, 3].astype(np.float32) / 255.0
    jr = float(spec["joint_radius"])

    polys = spec["polys"]
    joint_centers = {
        "head": spec["neck"],
        "arm_back": spec["shoulder_back"],
        "arm_front": spec["shoulder_front"],
        "leg_back": spec["hip_back"],
        "leg_front": spec["hip_front"],
    }

    part_masks: dict[str, np.ndarray] = {}
    for pname in ["head", "arm_back", "arm_front", "leg_back", "leg_front"]:
        pm = poly_mask((w, h), polys[pname], feather=1.0)
        jm = circle_mask((w, h), joint_centers[pname], jr, feather=2.0)
        part_masks[pname] = np.clip(np.maximum(pm, jm), 0.0, 1.0) * src_alpha

    # Prevent legs from bleeding into each other at crotch
    leg_overlap = np.minimum(part_masks["leg_back"], part_masks["leg_front"])
    if np.any(leg_overlap > 0.1):
        part_masks["leg_back"] = np.clip(part_masks["leg_back"] - part_masks["leg_front"] * 0.35, 0.0, 1.0)

    # Split both legs cleanly into thigh + shin around knee joint
    knee_r = jr * 0.92
    part_masks["thigh_back"], part_masks["shin_back"] = split_leg_at_knee(
        part_masks["leg_back"], spec["hip_back"], spec["knee_back"], spec["ankle_back"], knee_r
    )
    part_masks["thigh_front"], part_masks["shin_front"] = split_leg_at_knee(
        part_masks["leg_front"], spec["hip_front"], spec["knee_front"], spec["ankle_front"], knee_r
    )

    # Torso mask: everything inside torso_keep_poly minus head/arms (0% ghost alpha)
    torso_keep = poly_mask((w, h), spec["torso_keep_poly"], feather=1.0)
    non_torso = np.zeros((h, w), dtype=np.float32)
    for pname in ["head", "arm_back", "arm_front"]:
        non_torso = np.maximum(non_torso, poly_mask((w, h), polys[pname], feather=0.6))
    torso_alpha = np.clip(src_alpha * torso_keep * (1.0 - non_torso), 0.0, 1.0)

    torso_rgb = arr[:, :, :3].copy()
    if spec.get("inpaint_arm_front_on_torso", False):
        arm_on_torso = (poly_mask((w, h), polys["arm_front"], feather=0.0) > 0.5) & (torso_keep > 0.5) & (src_alpha > 0.5)
        valid_torso = (torso_alpha > 0.75) & (~arm_on_torso)
        torso_rgb = diffuse_inpaint(torso_rgb, valid_torso, arm_on_torso, steps=45)
        blurred = np.asarray(Image.fromarray(torso_rgb).filter(ImageFilter.GaussianBlur(radius=1.4)), dtype=np.uint8)
        torso_rgb = np.where(arm_on_torso[:, :, None], blurred, torso_rgb)
        torso_alpha = np.where(arm_on_torso, np.maximum(torso_alpha, src_alpha * torso_keep), torso_alpha)

    part_dir = OUT_DIR / name
    meta_parts: dict[str, Any] = {}
    for pname in ["arm_back", "thigh_back", "shin_back", "thigh_front", "shin_front", "head", "arm_front"]:
        rgba = arr.copy()
        rgba[:, :, 3] = np.clip(part_masks[pname] * 255.0, 0, 255).astype(np.uint8)
        meta_parts[pname] = save_cropped_part(rgba, part_dir / f"{pname}.png")

    # Remove superseded single-piece leg PNGs so the rig directory stays clean
    for old_leg in ["leg_back.png", "leg_front.png", "leg_back.png.import", "leg_front.png.import"]:
        old_p = part_dir / old_leg
        if old_p.exists():
            old_p.unlink()

    torso_rgba = np.zeros((h, w, 4), dtype=np.uint8)
    torso_rgba[:, :, :3] = torso_rgb
    torso_rgba[:, :, 3] = np.clip(torso_alpha * 255.0, 0, 255).astype(np.uint8)
    meta_parts["torso"] = save_cropped_part(torso_rgba, part_dir / "torso.png")

    return {
        "w": w,
        "h": h,
        "foot_y": spec["foot_y"],
        "pelvis": spec["pelvis"],
        "neck": spec["neck"],
        "shoulder_back": spec["shoulder_back"],
        "elbow_back": spec["elbow_back"],
        "hand_back": spec["hand_back"],
        "shoulder_front": spec["shoulder_front"],
        "elbow_front": spec["elbow_front"],
        "hand_front": spec["hand_front"],
        "hip_back": spec["hip_back"],
        "knee_back": spec["knee_back"],
        "ankle_back": spec["ankle_back"],
        "hip_front": spec["hip_front"],
        "knee_front": spec["knee_front"],
        "ankle_front": spec["ankle_front"],
        "parts": meta_parts,
    }


def render_preview(all_meta: dict[str, Any]) -> None:
    """Render an exploded-parts inspection sheet + 6-frame walk cycle preview."""
    # 1) Parts inspection sheet for all 6 zombies
    row_h = 260
    part_order = ["arm_back", "thigh_back", "shin_back", "thigh_front", "shin_front", "torso", "head", "arm_front"]
    sheet = Image.new("RGBA", (len(part_order) * 200 + 260, len(SPECS) * row_h + 40), (26, 28, 32, 255))
    draw = ImageDraw.Draw(sheet)
    for r, name in enumerate(SPECS.keys()):
        y0 = 20 + r * row_h
        draw.text((12, y0 + 8), name.upper(), fill=(250, 210, 100, 255))
        # Reassembled neutral composite first
        meta = all_meta[name]
        comp = Image.new("RGBA", (meta["w"], meta["h"]), (0, 0, 0, 0))
        for pname in part_order:
            pimg = Image.open(OUT_DIR / name / f"{pname}.png").convert("RGBA")
            pm = meta["parts"][pname]
            comp.alpha_composite(pimg, (pm["ox"], pm["oy"]))
        sc = min(190 / meta["w"], (row_h - 36) / meta["h"])
        comp_s = comp.resize((int(meta["w"] * sc), int(meta["h"] * sc)), Image.Resampling.LANCZOS)
        sheet.alpha_composite(comp_s, (24, y0 + 28))
        # Individual parts
        for c, pname in enumerate(part_order):
            pimg = Image.open(OUT_DIR / name / f"{pname}.png").convert("RGBA")
            psc = min(170 / max(1, pimg.width), (row_h - 46) / max(1, pimg.height))
            ps = pimg.resize((max(1, int(pimg.width * psc)), max(1, int(pimg.height * psc))), Image.Resampling.LANCZOS)
            px = 240 + c * 200 + (180 - ps.width) // 2
            py = y0 + 32 + (row_h - 46 - ps.height) // 2
            draw.rectangle([240 + c * 200, y0 + 24, 240 + c * 200 + 184, y0 + row_h - 10], outline=(60, 64, 72, 255))
            draw.text((246 + c * 200, y0 + 8), pname, fill=(160, 175, 195, 255))
            sheet.alpha_composite(ps, (px, py))
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)
    out_path = SCRATCH_DIR / "zombie_rig_parts_preview.png"
    sheet.save(out_path)
    print("Saved parts preview:", out_path)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    all_meta: dict[str, Any] = {}
    for name, spec in SPECS.items():
        all_meta[name] = build_rig(name, spec)
        print(f"Rigged {name}: {len(all_meta[name]['parts'])} parts")
    meta_path = OUT_DIR / "rig_meta.json"
    meta_path.write_text(json.dumps(all_meta, indent=2) + "\n", encoding="utf-8")
    print("Wrote", meta_path)
    render_preview(all_meta)


if __name__ == "__main__":
    main()
