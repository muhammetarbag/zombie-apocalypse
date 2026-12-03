#!/usr/bin/env python3
"""Build clean 6-part articulated Sprite2D rigs for all 5 WTO survivor sprites.

Splits each survivor (`rex_pistol`, `rex_rifle`, `rex_rpg`, `dax_smg`, `mia_rifle`)
into:
  - thigh_back, shin_back   (hip -> knee -> ankle, rounded knee hinge)
  - thigh_front, shin_front (hip -> knee -> ankle, rounded knee hinge)
  - body                    (torso + head + backpack, with jacket inpainted behind weapon_arm)
  - weapon_arm              (arms + weapon, pivots smoothly at shoulder toward crosshair!)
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
OUT_DIR = WTO_DIR / "survivor_rig"
SCRATCH_DIR = Path(
    "/home/muhammet/.gemini/antigravity-cli/brain/"
    "d24dce3c-9d3a-49b7-854b-85a472ad5654/scratch"
)

SPECS: dict[str, dict[str, Any]] = {
    "rex_pistol": {
        "pelvis": [90, 178],
        "shoulder": [76, 94],
        "muzzle": [206, 98],
        "barrel_deg": 15.0,
        "hip_back": [74, 184],
        "knee_back": [56, 240],
        "ankle_back": [30, 304],
        "hip_front": [112, 182],
        "knee_front": [146, 232],
        "ankle_front": [142, 288],
        "foot_y": 334,
        "joint_radius": 13,
        "polys": {
            "weapon_arm": [[54, 72], [116, 72], [215, 78], [215, 134], [116, 132], [58, 120]],
            "leg_back": [[0, 340], [34, 174], [102, 176], [96, 230], [56, 340]],
            "leg_front": [[96, 172], [148, 172], [182, 324], [122, 326], [104, 238]],
            "body_keep": [[12, 4], [146, 4], [148, 182], [24, 182]],
        },
    },
    "rex_rifle": {
        "pelvis": [96, 178],
        "shoulder": [76, 94],
        "muzzle": [232, 136],
        "barrel_deg": 19.0,
        "hip_back": [76, 184],
        "knee_back": [58, 242],
        "ankle_back": [34, 304],
        "hip_front": [118, 182],
        "knee_front": [152, 232],
        "ankle_front": [146, 290],
        "foot_y": 334,
        "joint_radius": 13,
        "polys": {
            "weapon_arm": [[50, 74], [122, 68], [239, 108], [239, 160], [126, 152], [52, 134]],
            "leg_back": [[0, 340], [38, 174], [108, 176], [100, 232], [62, 340]],
            "leg_front": [[100, 172], [154, 172], [188, 324], [126, 326], [108, 238]],
            "body_keep": [[12, 4], [150, 4], [152, 182], [26, 182]],
        },
    },
    "rex_rpg": {
        "pelvis": [108, 178],
        "shoulder": [88, 94],
        "muzzle": [254, 134],
        "barrel_deg": 20.0,
        "hip_back": [88, 184],
        "knee_back": [70, 242],
        "ankle_back": [46, 304],
        "hip_front": [128, 182],
        "knee_front": [164, 232],
        "ankle_front": [158, 290],
        "foot_y": 334,
        "joint_radius": 13,
        "polys": {
            "weapon_arm": [[0, 18], [86, 44], [262, 108], [262, 160], [116, 148], [62, 128], [0, 72]],
            "leg_back": [[12, 340], [50, 174], [118, 176], [112, 232], [74, 340]],
            "leg_front": [[112, 172], [166, 172], [200, 324], [138, 326], [120, 238]],
            "body_keep": [[44, 68], [86, 4], [162, 4], [164, 182], [44, 182]],
        },
    },
    "dax_smg": {
        "pelvis": [74, 180],
        "shoulder": [56, 94],
        "muzzle": [184, 136],
        "barrel_deg": 20.0,
        "hip_back": [58, 186],
        "knee_back": [46, 246],
        "ankle_back": [26, 308],
        "hip_front": [96, 184],
        "knee_front": [128, 236],
        "ankle_front": [130, 290],
        "foot_y": 336,
        "joint_radius": 13,
        "polys": {
            "weapon_arm": [[28, 76], [108, 74], [191, 108], [191, 168], [104, 162], [28, 146]],
            "leg_back": [[0, 340], [24, 176], [88, 178], [82, 236], [52, 340]],
            "leg_front": [[82, 174], [130, 174], [168, 326], [104, 328], [88, 240]],
            "body_keep": [[18, 4], [136, 4], [134, 184], [24, 184]],
        },
    },
    "mia_rifle": {
        "pelvis": [74, 178],
        "shoulder": [56, 96],
        "muzzle": [242, 148],
        "barrel_deg": 22.0,
        "hip_back": [56, 184],
        "knee_back": [40, 246],
        "ankle_back": [20, 308],
        "hip_front": [92, 182],
        "knee_front": [126, 236],
        "ankle_front": [122, 292],
        "foot_y": 336,
        "joint_radius": 12,
        "polys": {
            "weapon_arm": [[32, 74], [122, 74], [249, 126], [249, 170], [118, 144], [32, 134]],
            "leg_back": [[0, 340], [22, 174], [84, 176], [74, 236], [42, 340]],
            "leg_front": [[76, 172], [124, 172], [160, 326], [100, 328], [86, 238]],
            "body_keep": [[16, 4], [126, 4], [128, 182], [20, 182]],
        },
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
    return np.clip((radius - dist) / max(0.5, feather) + 0.5, 0.0, 1.0).astype(np.float32)


def diffuse_inpaint(rgb: np.ndarray, valid_mask: np.ndarray, fill_mask: np.ndarray, steps: int = 44) -> np.ndarray:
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
            sk = np.roll(np.roll(known, dy, axis=0), dx, axis=1)
            sr = np.roll(np.roll(out, dy, axis=0), dx, axis=1)
            wt = 1.0 if (dy == 0 or dx == 0) else 0.7
            m = sk.astype(np.float32) * wt
            acc += sr * m[:, :, None]
            wsum += m
        fillable = target & (wsum > 0.01)
        if not np.any(fillable):
            break
        out[fillable] = acc[fillable] / wsum[fillable, None]
        known[fillable] = True
        target[fillable] = False
    return np.clip(out, 0, 255).astype(np.uint8)


def split_leg_at_knee(
    leg_alpha: np.ndarray,
    hip: list[int],
    knee: list[int],
    ankle: list[int],
    knee_radius: float,
) -> tuple[np.ndarray, np.ndarray]:
    h, w = leg_alpha.shape
    yy, xx = np.mgrid[0:h, 0:w]
    hx, hy = float(hip[0]), float(hip[1])
    kx, ky = float(knee[0]), float(knee[1])
    ax, ay = float(ankle[0]), float(ankle[1])
    v1x, v1y = kx - hx, ky - hy
    v2x, v2y = ax - kx, ay - ky
    l1 = max(1.0, math.hypot(v1x, v1y))
    l2 = max(1.0, math.hypot(v2x, v2y))
    dx = v1x / l1 + v2x / l2
    dy = v1y / l1 + v2y / l2
    dl = max(1.0, math.hypot(dx, dy))
    dx /= dl
    dy /= dl
    signed = (xx - kx) * dx + (yy - ky) * dy
    dist_knee = np.hypot(xx - kx, yy - ky)
    knee_cap = np.clip((knee_radius - dist_knee) / 2.0 + 0.5, 0.0, 1.0).astype(np.float32)
    thigh_half = np.clip((-signed) / 2.5 + 0.5, 0.0, 1.0).astype(np.float32)
    shin_half = np.clip((signed) / 2.5 + 0.5, 0.0, 1.0).astype(np.float32)
    return (
        np.clip(np.maximum(thigh_half, knee_cap), 0.0, 1.0) * leg_alpha,
        np.clip(np.maximum(shin_half, knee_cap), 0.0, 1.0) * leg_alpha,
    )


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


def build_survivor_rig(name: str, spec: dict[str, Any]) -> dict[str, Any]:
    src = Image.open(WTO_DIR / f"{name}.png").convert("RGBA")
    arr = np.asarray(src, dtype=np.uint8)
    h, w = arr.shape[:2]
    src_alpha = arr[:, :, 3].astype(np.float32) / 255.0
    jr = float(spec["joint_radius"])
    polys = spec["polys"]

    # Weapon arm (arms + weapon, rounded shoulder cap)
    arm_poly = poly_mask((w, h), polys["weapon_arm"], feather=0.8)
    sh_cap = circle_mask((w, h), spec["shoulder"], jr, feather=2.0)
    weapon_arm_alpha = np.clip(np.maximum(arm_poly, sh_cap), 0.0, 1.0) * src_alpha

    # Legs (rounded hip caps + knee split)
    leg_back_raw = np.clip(
        np.maximum(poly_mask((w, h), polys["leg_back"], feather=0.8),
                   circle_mask((w, h), spec["hip_back"], jr, feather=2.0)),
        0.0, 1.0,
    ) * src_alpha
    leg_front_raw = np.clip(
        np.maximum(poly_mask((w, h), polys["leg_front"], feather=0.8),
                   circle_mask((w, h), spec["hip_front"], jr, feather=2.0)),
        0.0, 1.0,
    ) * src_alpha
    leg_back_raw = np.clip(leg_back_raw - leg_front_raw * 0.35, 0.0, 1.0)

    knee_r = jr * 0.90
    thigh_back, shin_back = split_leg_at_knee(
        leg_back_raw, spec["hip_back"], spec["knee_back"], spec["ankle_back"], knee_r
    )
    thigh_front, shin_front = split_leg_at_knee(
        leg_front_raw, spec["hip_front"], spec["knee_front"], spec["ankle_front"], knee_r
    )

    # Body (head + torso + backpack), inpainting jacket fabric behind weapon_arm so rotating arm reveals jacket, never holes!
    body_keep = poly_mask((w, h), polys["body_keep"], feather=0.8)
    body_base_alpha = np.clip(src_alpha * body_keep, 0.0, 1.0)
    arm_on_body = (arm_poly > 0.45) & (body_keep > 0.5) & (src_alpha > 0.5)
    # Don't inpaint the head (y < shoulder.y - 16) — keep face crisp
    arm_on_body &= (np.arange(h)[:, None] >= spec["shoulder"][1] - 12)
    valid_body = (body_base_alpha > 0.75) & (~arm_on_body)
    body_rgb = diffuse_inpaint(arr[:, :, :3], valid_body, arm_on_body, steps=46)
    blurred = np.asarray(Image.fromarray(body_rgb).filter(ImageFilter.GaussianBlur(radius=1.3)), dtype=np.uint8)
    body_rgb = np.where(arm_on_body[:, :, None], blurred, body_rgb)
    # Remove exterior weapon barrel/hands extending outside body silhouette
    exterior_arm = (arm_poly > 0.5) & (body_keep < 0.5)
    body_alpha = np.where(exterior_arm, 0.0, body_base_alpha)

    part_dir = OUT_DIR / name
    parts_meta: dict[str, Any] = {}
    for pname, mask in [
        ("thigh_back", thigh_back),
        ("shin_back", shin_back),
        ("thigh_front", thigh_front),
        ("shin_front", shin_front),
        ("weapon_arm", weapon_arm_alpha),
    ]:
        rgba = arr.copy()
        rgba[:, :, 3] = np.clip(mask * 255.0, 0, 255).astype(np.uint8)
        parts_meta[pname] = save_cropped_part(rgba, part_dir / f"{pname}.png")

    body_rgba = np.zeros((h, w, 4), dtype=np.uint8)
    body_rgba[:, :, :3] = body_rgb
    body_rgba[:, :, 3] = np.clip(body_alpha * 255.0, 0, 255).astype(np.uint8)
    parts_meta["body"] = save_cropped_part(body_rgba, part_dir / "body.png")

    return {
        "w": w,
        "h": h,
        "foot_y": spec["foot_y"],
        "pelvis": spec["pelvis"],
        "shoulder": spec["shoulder"],
        "muzzle": spec["muzzle"],
        "barrel_deg": spec["barrel_deg"],
        "hip_back": spec["hip_back"],
        "knee_back": spec["knee_back"],
        "hip_front": spec["hip_front"],
        "knee_front": spec["knee_front"],
        "parts": parts_meta,
    }


def render_preview(all_meta: dict[str, Any]) -> None:
    part_order = ["thigh_back", "shin_back", "thigh_front", "shin_front", "body", "weapon_arm"]
    row_h = 250
    sheet = Image.new("RGBA", (len(part_order) * 180 + 230, len(SPECS) * row_h + 30), (26, 28, 32, 255))
    draw = ImageDraw.Draw(sheet)
    for r, name in enumerate(SPECS.keys()):
        y0 = 16 + r * row_h
        draw.text((12, y0 + 4), name.upper(), fill=(250, 210, 100, 255))
        meta = all_meta[name]
        comp = Image.new("RGBA", (meta["w"], meta["h"]), (0, 0, 0, 0))
        for pname in part_order:
            pimg = Image.open(OUT_DIR / name / f"{pname}.png").convert("RGBA")
            pm = meta["parts"][pname]
            comp.alpha_composite(pimg, (pm["ox"], pm["oy"]))
        sc = min(175 / meta["w"], (row_h - 34) / meta["h"])
        cs = comp.resize((int(meta["w"] * sc), int(meta["h"] * sc)), Image.Resampling.LANCZOS)
        sheet.alpha_composite(cs, (20, y0 + 24))
        for c, pname in enumerate(part_order):
            pimg = Image.open(OUT_DIR / name / f"{pname}.png").convert("RGBA")
            psc = min(155 / max(1, pimg.width), (row_h - 42) / max(1, pimg.height))
            ps = pimg.resize((max(1, int(pimg.width * psc)), max(1, int(pimg.height * psc))), Image.Resampling.LANCZOS)
            px = 220 + c * 180 + (164 - ps.width) // 2
            py = y0 + 28 + (row_h - 42 - ps.height) // 2
            draw.rectangle([220 + c * 180, y0 + 22, 220 + c * 180 + 168, y0 + row_h - 8], outline=(60, 64, 72, 255))
            draw.text((226 + c * 180, y0 + 6), pname, fill=(160, 175, 195, 255))
            sheet.alpha_composite(ps, (px, py))
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)
    out = SCRATCH_DIR / "survivor_rig_preview.png"
    sheet.save(out)
    print("Saved preview:", out)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    all_meta: dict[str, Any] = {}
    for name, spec in SPECS.items():
        all_meta[name] = build_survivor_rig(name, spec)
        print(f"Rigged survivor {name}: {len(all_meta[name]['parts'])} parts")
    (OUT_DIR / "rig_meta.json").write_text(json.dumps(all_meta, indent=2) + "\n", encoding="utf-8")
    render_preview(all_meta)


if __name__ == "__main__":
    main()
