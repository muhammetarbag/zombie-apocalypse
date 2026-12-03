#!/usr/bin/env python3
"""Generate Phase 3 WTO visual assets:
  1) 2nd Boss `acid_titan` (hand-drawn toxic mutated titan sprite + 8-part rig)
  2) Weapon icons: `assets/ui/weapons/sniper.png` and `flamethrower.png`
  3) Supply crate sprite: `assets/wto/supply_crate.png`
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
WTO_DIR = ROOT / "assets" / "wto"
RIG_DIR = WTO_DIR / "rig"
WPN_DIR = ROOT / "assets" / "ui" / "weapons"


def tint_acid_titan(img: Image.Image) -> Image.Image:
    """Transform the Gate Boss artwork into the bioluminescent Acid Titan variant."""
    rgba = np.asarray(img.convert("RGBA"), dtype=np.float32)
    r, g, b, a = rgba[:, :, 0], rgba[:, :, 1], rgba[:, :, 2], rgba[:, :, 3]
    mask = a > 15.0

    # Detect crimson blood/wounds (high R relative to G/B) -> turn into glowing toxic acid!
    is_red = mask & (r > g * 1.28) & (r > 65.0)
    # Detect bright bone spikes (high luminance, low saturation) -> toxic chartreuse glow!
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    sat = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
    is_spike = mask & (lum > 145.0) & (sat < 55.0)

    # Shift base flesh to dark radioactive olive-slate while preserving ink outlines
    nr = r * 0.62 + g * 0.10
    ng = g * 0.96 + r * 0.14 + 6.0
    nb = b * 0.66 + g * 0.12

    # Apply neon toxic acid glow to wounds/veins
    nr = np.where(is_red, 95.0 + (r - g) * 0.45, nr)
    ng = np.where(is_red, np.minimum(255.0, 215.0 + r * 0.25), ng)
    nb = np.where(is_red, 42.0, nb)

    # Apply acid-tipped bone tint to spikes
    nr = np.where(is_spike, np.minimum(255.0, r * 0.72 + 25.0), nr)
    ng = np.where(is_spike, np.minimum(255.0, g * 1.18 + 20.0), ng)
    nb = np.where(is_spike, b * 0.52, nb)

    # Keep dark ink outlines jet-dark for hand-drawn crispness
    is_ink = lum < 36.0
    nr = np.where(is_ink, r, nr)
    ng = np.where(is_ink, g, ng)
    nb = np.where(is_ink, b, nb)

    out = np.stack([np.clip(nr, 0, 255), np.clip(ng, 0, 255), np.clip(nb, 0, 255), a], axis=-1).astype(np.uint8)
    result = Image.fromarray(out, mode="RGBA")
    return result


def build_acid_titan() -> None:
    src_boss = Image.open(WTO_DIR / "zombie_boss.png").convert("RGBA")
    acid_full = tint_acid_titan(src_boss)
    acid_full.save(WTO_DIR / "zombie_acid_titan.png", optimize=True)

    # Build 8-part rig directly from boss rig parts
    boss_dir = RIG_DIR / "boss"
    acid_dir = RIG_DIR / "acid_titan"
    acid_dir.mkdir(parents=True, exist_ok=True)
    for pname in ["arm_back", "thigh_back", "shin_back", "thigh_front", "shin_front", "torso", "head", "arm_front"]:
        part = Image.open(boss_dir / f"{pname}.png").convert("RGBA")
        tinted = tint_acid_titan(part)
        tinted.save(acid_dir / f"{pname}.png", optimize=True)

    meta_path = RIG_DIR / "rig_meta.json"
    meta: dict[str, Any] = json.loads(meta_path.read_text(encoding="utf-8"))
    meta["acid_titan"] = json.loads(json.dumps(meta["boss"]))
    meta_path.write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    print("Built acid_titan sprite + 8-part rig")


def build_sniper_icon() -> None:
    """Crisp hand-drawn anti-materiel sniper rifle icon (320x180)."""
    im = Image.new("RGBA", (320, 180), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ink = (18, 18, 20, 255)
    steel = (64, 70, 76, 255)
    steel_hi = (108, 116, 124, 255)
    olive = (78, 86, 62, 255)
    olive_hi = (106, 116, 84, 255)

    # Stock & cheek rest
    d.polygon([(20, 108), (78, 92), (82, 116), (26, 128)], fill=olive, outline=ink, width=3)
    d.rounded_rectangle([32, 82, 74, 96], radius=4, fill=(44, 46, 48, 255), outline=ink, width=3)
    # Grip
    d.polygon([(82, 104), (98, 104), (92, 134), (76, 132)], fill=(46, 48, 52, 255), outline=ink, width=3)
    # Magazine
    d.polygon([(114, 106), (140, 106), (136, 136), (112, 134)], fill=(42, 46, 52, 255), outline=ink, width=3)
    # Receiver & handguard
    d.rounded_rectangle([76, 84, 198, 108], radius=4, fill=olive_hi, outline=ink, width=3)
    d.rectangle([82, 86, 152, 98], fill=steel, outline=ink, width=2)
    # Long fluted barrel + heavy muzzle brake
    d.rectangle([194, 88, 294, 98], fill=steel, outline=ink, width=3)
    d.line([(198, 91), (290, 91)], fill=steel_hi, width=2)
    d.rounded_rectangle([288, 83, 308, 103], radius=2, fill=(48, 52, 56, 255), outline=ink, width=3)
    # Bipod folded
    d.line([(186, 108), (218, 126)], fill=ink, width=5)
    d.line([(186, 108), (218, 126)], fill=steel_hi, width=2)
    # High-power tactical scope
    d.rectangle([104, 72, 112, 86], fill=ink)
    d.rectangle([144, 72, 152, 86], fill=ink)
    d.rounded_rectangle([88, 58, 174, 76], radius=5, fill=(38, 42, 46, 255), outline=ink, width=3)
    d.rounded_rectangle([168, 54, 192, 80], radius=4, fill=(46, 52, 58, 255), outline=ink, width=3)
    d.ellipse([186, 58, 193, 76], fill=(86, 195, 220, 255), outline=ink, width=2)
    # Bolt handle
    d.line([(96, 92), (104, 104)], fill=steel_hi, width=3)
    d.ellipse([101, 101, 109, 109], fill=steel_hi, outline=ink, width=2)

    WPN_DIR.mkdir(parents=True, exist_ok=True)
    im.save(WPN_DIR / "sniper.png", optimize=True)
    print("Built sniper.png")


def build_flamethrower_icon() -> None:
    """Crisp hand-drawn heavy industrial flamethrower icon (320x180)."""
    im = Image.new("RGBA", (320, 180), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ink = (18, 18, 20, 255)
    rust = (146, 62, 34, 255)
    rust_hi = (196, 94, 46, 255)
    steel = (68, 72, 76, 255)
    brass = (204, 156, 62, 255)

    # Pressurized fuel canister underneath
    d.rounded_rectangle([94, 104, 212, 140], radius=16, fill=rust, outline=ink, width=3)
    d.rounded_rectangle([104, 110, 202, 120], radius=6, fill=rust_hi)
    # Warning hazard stripes on tank
    for sx in range(126, 182, 14):
        d.line([(sx, 106), (sx - 8, 138)], fill=(238, 184, 52, 255), width=4)
    # Rear stock + handle
    d.rounded_rectangle([26, 82, 82, 106], radius=4, fill=(52, 54, 58, 255), outline=ink, width=3)
    d.polygon([(74, 102), (94, 102), (86, 136), (66, 132)], fill=(44, 46, 50, 255), outline=ink, width=3)
    # Main nozzle body + cooling shroud
    d.rounded_rectangle([72, 72, 246, 104], radius=6, fill=steel, outline=ink, width=3)
    for vx in range(138, 232, 14):
        d.ellipse([vx, 82, vx + 8, 94], fill=(24, 24, 26, 255))
    # Fuel hose + brass regulator
    d.line([(106, 104), (106, 92)], fill=brass, width=6)
    d.ellipse([96, 60, 116, 80], fill=brass, outline=ink, width=3)
    # Igniter nozzle + pilot flame!
    d.rounded_rectangle([244, 74, 286, 102], radius=4, fill=(54, 58, 62, 255), outline=ink, width=3)
    d.line([(260, 102), (288, 110)], fill=brass, width=4)
    d.polygon([(288, 88), (308, 76), (304, 92), (314, 98), (290, 100)], fill=(255, 130, 32, 255), outline=ink, width=2)
    d.polygon([(291, 90), (303, 84), (301, 95)], fill=(255, 232, 120, 255))

    im.save(WPN_DIR / "flamethrower.png", optimize=True)
    print("Built flamethrower.png")


def build_supply_crate() -> None:
    """Hand-drawn isometric military supply crate (128x128)."""
    im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ink = (20, 18, 16, 255)
    top_col = (118, 126, 78, 255)
    left_col = (84, 92, 56, 255)
    right_col = (64, 70, 44, 255)
    band = (232, 178, 54, 255)

    # Isometric crate faces
    top_poly = [(64, 26), (112, 48), (64, 70), (16, 48)]
    left_poly = [(16, 48), (64, 70), (64, 112), (16, 90)]
    right_poly = [(112, 48), (64, 70), (64, 112), (112, 90)]
    d.polygon(left_poly, fill=left_col, outline=ink, width=3)
    d.polygon(right_poly, fill=right_col, outline=ink, width=3)
    d.polygon(top_poly, fill=top_col, outline=ink, width=3)

    # Yellow supply cross / straps
    d.line([(40, 37), (88, 59)], fill=band, width=7)
    d.line([(88, 37), (40, 59)], fill=band, width=7)
    d.line([(40, 59), (40, 101)], fill=band, width=6)
    d.line([(88, 59), (88, 101)], fill=band, width=6)
    # Re-ink edges cleanly
    d.polygon(left_poly, outline=ink, width=3)
    d.polygon(right_poly, outline=ink, width=3)
    d.polygon(top_poly, outline=ink, width=3)
    # Corner metal brackets
    for pt in [(16, 48), (112, 48), (64, 70), (64, 112)]:
        d.rectangle([pt[0] - 4, pt[1] - 4, pt[0] + 4, pt[1] + 4], fill=(48, 50, 54, 255), outline=ink, width=2)

    im.save(WTO_DIR / "supply_crate.png", optimize=True)
    print("Built supply_crate.png")


def main() -> None:
    build_acid_titan()
    build_sniper_icon()
    build_flamethrower_icon()
    build_supply_crate()


if __name__ == "__main__":
    main()
