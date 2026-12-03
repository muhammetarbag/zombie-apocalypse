#!/usr/bin/env python3
"""
Builds 24 character x weapon articulated arm sprites (Rex/Dax/Mia x 8 weapons)
plus matching comic weapon icons and a visual verification contact sheet.
Preserves the 5 native hand-drawn exact-match arms (rex+pistol, rex+assault_rifle,
rex+rpg, dax+smg, mia+rifle) and renders 2x-supersampled comic-inked weapon+arm
composites for every other combination so every character visibly holds the exact
weapon equipped in battle.
"""

import json
import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RIG_DIR = ROOT / "assets" / "wto" / "survivor_rig"
ARMS_DIR = RIG_DIR / "arms"
UI_WEAPONS_DIR = ROOT / "assets" / "ui" / "weapons"
RIG_META_PATH = RIG_DIR / "rig_meta.json"
OUT_META_PATH = RIG_DIR / "weapon_arms_meta.json"
UI_MOUNTS_PATH = RIG_DIR / "weapon_ui_mounts.json"
SHEET_PATH = Path("/home/muhammet/.gemini/antigravity-cli/brain/d24dce3c-9d3a-49b7-854b-85a472ad5654/scratch/weapon_arms_sheet.png")

INK = (20, 16, 15, 255)

CHARACTERS = {
    "rex": {
        "base_rig": "rex_pistol",
        "shoulder": (76, 94),
        "sleeve_base": (66, 68, 63, 255),
        "sleeve_shadow": (42, 44, 40, 255),
        "sleeve_hi": (92, 94, 88, 255),
        "vest_base": (54, 56, 52, 255),
        "strap_col": (108, 106, 68, 255),
        "skin_base": (218, 156, 122, 255),
        "skin_shadow": (176, 114, 84, 255),
        "hand_base": (218, 156, 122, 255),
        "hand_shadow": (172, 112, 82, 255),
        "bare_arms": False,
        "gloved": False,
    },
    "dax": {
        "base_rig": "dax_smg",
        "shoulder": (56, 94),
        "sleeve_base": (216, 154, 118, 255),
        "sleeve_shadow": (174, 112, 80, 255),
        "sleeve_hi": (236, 182, 148, 255),
        "vest_base": (42, 44, 48, 255),
        "strap_col": (66, 68, 72, 255),
        "skin_base": (216, 154, 118, 255),
        "skin_shadow": (174, 112, 80, 255),
        "hand_base": (216, 154, 118, 255),
        "hand_shadow": (172, 110, 78, 255),
        "bare_arms": True,
        "gloved": False,
    },
    "mia": {
        "base_rig": "mia_rifle",
        "shoulder": (56, 96),
        "sleeve_base": (96, 102, 66, 255),
        "sleeve_shadow": (66, 72, 46, 255),
        "sleeve_hi": (122, 128, 86, 255),
        "vest_base": (82, 88, 56, 255),
        "strap_col": (56, 66, 48, 255),
        "skin_base": (222, 168, 138, 255),
        "skin_shadow": (182, 126, 98, 255),
        "hand_base": (48, 50, 54, 255),
        "hand_shadow": (30, 32, 35, 255),
        "bare_arms": False,
        "gloved": True,
    },
}

# Exact hand-drawn native rigs we preserve 1:1
NATIVE_EXACT = {
    ("rex", "pistol"): "rex_pistol",
    ("rex", "assault_rifle"): "rex_rifle",
    ("rex", "rpg"): "rex_rpg",
    ("dax", "smg"): "dax_smg",
    ("mia", "rifle"): "mia_rifle",
}

WEAPONS = ["pistol", "smg", "shotgun", "rifle", "assault_rifle", "sniper", "flamethrower", "rpg"]

# Exact 2x horizontal mount anchors for every weapon in draw_weapon_horizontal()
# coordinates (W=520, H=220, cy=110).
HORIZONTAL_MOUNTS = {
    "pistol": {
        "red_dot": (256, 88),
        "laser": (294, 124),
        "flash_hider": (332, 100),
        "extended_mag": (214, 164),
        "heavy_barrel": (318, 100),
    },
    "smg": {
        "red_dot": (244, 90),
        "laser": (324, 124),
        "flash_hider": (378, 107),
        "extended_mag": (274, 188),
        "heavy_barrel": (360, 107),
    },
    "shotgun": {
        "red_dot": (228, 92),
        "laser": (392, 124),
        "flash_hider": (448, 102),
        "extended_mag": (412, 116),
        "heavy_barrel": (418, 102),
    },
    "rifle": {
        "red_dot": (236, 66),
        "laser": (340, 122),
        "flash_hider": (458, 99),
        "extended_mag": (242, 144),
        "heavy_barrel": (412, 99),
    },
    "assault_rifle": {
        "red_dot": (244, 88),
        "laser": (336, 124),
        "flash_hider": (448, 105),
        "extended_mag": (268, 174),
        "heavy_barrel": (406, 105),
    },
    "sniper": {
        "red_dot": (238, 60),
        "laser": (338, 128),
        "flash_hider": (500, 104),
        "extended_mag": (248, 166),
        "heavy_barrel": (428, 104),
    },
    "flamethrower": {
        "red_dot": (260, 86),
        "laser": (364, 128),
        "flash_hider": (462, 108),
        "extended_mag": (290, 172),
        "heavy_barrel": (420, 108),
    },
    "rpg": {
        "red_dot": (256, 90),
        "laser": (332, 124),
        "flash_hider": (490, 110),
        "extended_mag": (224, 164),
        "heavy_barrel": (424, 110),
    },
}

# Measured 1x pixel mount anchors on the 5 preserved native hand-drawn character arms
NATIVE_MOUNTS = {
    "rex_pistol": {
        "red_dot": [182.0, 86.0],
        "laser": [194.0, 105.0],
        "flash_hider": [206.0, 98.0],
        "extended_mag": [174.0, 122.0],
        "heavy_barrel": [200.0, 96.0],
    },
    "rex_rifle": {
        "red_dot": [146.0, 94.0],
        "laser": [192.0, 128.0],
        "flash_hider": [232.0, 136.0],
        "extended_mag": [146.0, 152.0],
        "heavy_barrel": [214.0, 130.0],
    },
    "rex_rpg": {
        "red_dot": [158.0, 86.0],
        "laser": [194.0, 114.0],
        "flash_hider": [254.0, 134.0],
        "extended_mag": [168.0, 124.0],
        "heavy_barrel": [226.0, 124.0],
    },
    "dax_smg": {
        "red_dot": [126.0, 98.0],
        "laser": [162.0, 130.0],
        "flash_hider": [184.0, 136.0],
        "extended_mag": [144.0, 168.0],
        "heavy_barrel": [174.0, 133.0],
    },
    "mia_rifle": {
        "red_dot": [134.0, 84.0],
        "laser": [182.0, 128.0],
        "flash_hider": [242.0, 148.0],
        "extended_mag": [134.0, 132.0],
        "heavy_barrel": [210.0, 136.0],
    },
}


def poly(d: ImageDraw.ImageDraw, pts, fill, outline=INK, width=5):
    d.polygon(pts, fill=fill)
    if outline and width > 0:
        d.line(list(pts) + [pts[0]], fill=outline, width=width, joint="curve")


def rrect(d: ImageDraw.ImageDraw, box, radius, fill, outline=INK, width=5):
    d.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def draw_weapon_horizontal(weapon_id: str) -> tuple[Image.Image, tuple[int, int], tuple[int, int], tuple[int, int]]:
    """
    Draws a high-res (2x) comic-inked horizontal weapon pointing right (+X).
    Returns:
      img (RGBA, 520x220),
      trigger_grip_px (in 2x coords),
      forend_grip_px (in 2x coords),
      muzzle_px (in 2x coords)
    """
    W, H = 520, 220
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cy = 110

    steel_dark = (46, 50, 56, 255)
    steel_mid = (72, 78, 86, 255)
    steel_hi = (118, 126, 136, 255)
    black_gun = (34, 36, 40, 255)
    wood_base = (128, 78, 42, 255)
    wood_dark = (88, 50, 26, 255)
    wood_hi = (164, 108, 62, 255)
    olive = (84, 96, 60, 255)
    olive_dark = (58, 68, 42, 255)

    if weapon_id == "pistol":
        # Compact 9mm pistol
        # Grip
        poly(d, [(210, cy + 4), (242, cy + 4), (232, cy + 56), (196, cy + 54)], black_gun, INK, 5)
        # Trigger guard
        d.line([(236, cy + 8), (262, cy + 8), (262, cy + 28), (236, cy + 28)], fill=INK, width=5)
        # Lower frame
        rrect(d, [206, cy - 2, 314, cy + 12], 3, steel_dark, INK, 5)
        # Slide
        rrect(d, [204, cy - 22, 322, cy + 2], 4, steel_mid, INK, 5)
        d.line([(212, cy - 16), (314, cy - 16)], fill=steel_hi, width=4)
        # Slide serrations
        for sx in range(218, 240, 7):
            d.line([(sx, cy - 18), (sx - 3, cy - 4)], fill=INK, width=3)
        # Front sight + barrel tip
        d.rectangle([310, cy - 27, 318, cy - 20], fill=steel_dark, outline=INK, width=2)
        rrect(d, [320, cy - 16, 330, cy - 4], 2, black_gun, INK, 4)
        return img, (224, cy + 20), (248, cy + 24), (332, cy - 10)

    elif weapon_id == "smg":
        # MP5-style compact SMG
        # Collapsible wire stock
        rrect(d, [118, cy - 10, 130, cy + 24], 3, black_gun, INK, 5)
        d.line([(128, cy - 4), (196, cy - 4)], fill=steel_dark, width=9)
        d.line([(128, cy - 4), (196, cy - 4)], fill=INK, width=3)
        # Pistol grip
        poly(d, [(196, cy + 8), (224, cy + 8), (212, cy + 54), (186, cy + 50)], black_gun, INK, 5)
        # Curved vertical 30-rd SMG magazine (iconic!)
        poly(d, [(254, cy + 12), (278, cy + 12), (288, cy + 78), (262, cy + 82)], steel_dark, INK, 5)
        d.line([(264, cy + 18), (272, cy + 74)], fill=steel_hi, width=3)
        # Receiver body
        rrect(d, [188, cy - 18, 294, cy + 14], 5, steel_mid, INK, 5)
        d.line([(196, cy - 12), (288, cy - 12)], fill=steel_hi, width=4)
        # Handguard
        rrect(d, [288, cy - 14, 348, cy + 12], 5, black_gun, INK, 5)
        # Compact hooded front sight + stubby barrel
        rrect(d, [346, cy - 10, 376, cy + 4], 3, steel_dark, INK, 5)
        d.ellipse([348, cy - 24, 364, cy - 8], fill=steel_mid, outline=INK, width=4)
        # Rear drum sight
        rrect(d, [202, cy - 26, 224, cy - 16], 3, steel_dark, INK, 4)
        return img, (206, cy + 24), (316, cy + 8), (378, cy - 3)

    elif weapon_id == "shotgun":
        # Classic 12-Gauge Pump-Action Shotgun (warm walnut wood stock + ribbed pump + twin barrels!)
        # Rich wooden buttstock
        poly(d, [
            (72, cy - 2), (178, cy - 8), (198, cy + 14), (168, cy + 26), (72, cy + 36)
        ], wood_base, INK, 6)
        # Buttpad
        rrect(d, [64, cy - 4, 78, cy + 38], 3, black_gun, INK, 5)
        # Wood grain highlight
        d.line([(86, cy + 8), (166, cy + 4)], fill=wood_hi, width=5)
        d.line([(86, cy + 22), (160, cy + 16)], fill=wood_dark, width=4)
        # Steel receiver
        rrect(d, [178, cy - 16, 276, cy + 16], 5, steel_dark, INK, 5)
        d.line([(186, cy - 10), (268, cy - 10)], fill=steel_hi, width=4)
        # Ejection port
        rrect(d, [218, cy - 10, 254, cy + 2], 2, (148, 152, 158, 255), INK, 3)
        # Trigger guard
        d.line([(194, cy + 16), (222, cy + 16), (222, cy + 30), (194, cy + 30)], fill=INK, width=5)
        # Upper long barrel + lower tubular magazine (unmistakable twin tube!)
        rrect(d, [274, cy - 15, 444, cy - 1], 3, steel_mid, INK, 5)
        d.line([(280, cy - 11), (438, cy - 11)], fill=steel_hi, width=3)
        rrect(d, [274, cy, 412, cy + 12], 3, steel_dark, INK, 5)
        # Barrel clamp
        rrect(d, [398, cy - 16, 410, cy + 14], 2, black_gun, INK, 4)
        # Iconic warm wood ribbed pump forend!
        rrect(d, [294, cy - 2, 372, cy + 20], 6, wood_base, INK, 5)
        d.line([(302, cy + 4), (364, cy + 4)], fill=wood_hi, width=4)
        for rx in range(306, 366, 10):
            d.line([(rx, cy + 1), (rx, cy + 18)], fill=wood_dark, width=3)
        # Brass front bead sight
        d.ellipse([434, cy - 22, 444, cy - 13], fill=(238, 198, 86, 255), outline=INK, width=3)
        return img, (186, cy + 18), (332, cy + 14), (448, cy - 8)

    elif weapon_id == "rifle":
        # Scoped Bolt-Action Marksman Rifle (full wood stock + scope + slender barrel)
        # Full wood stock + forestock
        poly(d, [
            (74, cy - 2), (176, cy - 10), (350, cy - 8), (350, cy + 12),
            (204, cy + 16), (174, cy + 28), (74, cy + 34)
        ], wood_base, INK, 6)
        rrect(d, [68, cy - 4, 80, cy + 36], 3, black_gun, INK, 5)
        d.line([(90, cy + 8), (338, cy + 2)], fill=wood_hi, width=4)
        # Magazine box
        rrect(d, [224, cy + 12, 260, cy + 34], 3, steel_dark, INK, 5)
        # Receiver + long slender barrel
        rrect(d, [186, cy - 20, 286, cy - 4], 4, steel_mid, INK, 5)
        rrect(d, [284, cy - 17, 454, cy - 5], 3, steel_dark, INK, 5)
        d.line([(290, cy - 13), (448, cy - 13)], fill=steel_hi, width=3)
        # Bolt handle
        d.line([(216, cy - 12), (226, cy + 2)], fill=steel_hi, width=5)
        d.ellipse([220, cy - 2, 232, cy + 10], fill=steel_mid, outline=INK, width=3)
        # Scope rings + telescopic scope
        d.rectangle([208, cy - 32, 218, cy - 18], fill=black_gun, outline=INK, width=3)
        d.rectangle([254, cy - 32, 264, cy - 18], fill=black_gun, outline=INK, width=3)
        rrect(d, [182, cy - 46, 284, cy - 28], 5, steel_dark, INK, 5)
        rrect(d, [274, cy - 50, 298, cy - 24], 5, steel_mid, INK, 5)
        d.ellipse([288, cy - 46, 297, cy - 28], fill=(90, 176, 224, 255), outline=INK, width=2)
        return img, (186, cy + 18), (312, cy + 10), (458, cy - 11)

    elif weapon_id == "assault_rifle":
        # Tactical M4 / AR Carbine (black collapsible stock, curved 30-rd mag, A-frame front sight)
        # Collapsible stock
        poly(d, [(86, cy - 16), (144, cy - 12), (144, cy + 12), (126, cy + 28), (86, cy + 28)], black_gun, INK, 5)
        rrect(d, [140, cy - 12, 184, cy + 2], 3, steel_dark, INK, 5)
        # Pistol grip
        poly(d, [(184, cy + 10), (210, cy + 10), (196, cy + 54), (172, cy + 48)], black_gun, INK, 5)
        # Curved STANAG 30-rd magazine
        poly(d, [(240, cy + 12), (274, cy + 12), (284, cy + 64), (250, cy + 68)], steel_mid, INK, 5)
        d.line([(256, cy + 18), (264, cy + 60)], fill=steel_hi, width=3)
        # Upper & lower receiver + picatinny rail
        rrect(d, [178, cy - 20, 290, cy + 14], 4, steel_dark, INK, 5)
        d.line([(186, cy - 14), (284, cy - 14)], fill=steel_hi, width=4)
        # Rear sight / carry optic
        rrect(d, [196, cy - 32, 234, cy - 18], 3, black_gun, INK, 4)
        # Ribbed tactical handguard
        rrect(d, [288, cy - 18, 368, cy + 12], 5, black_gun, INK, 5)
        for vx in range(298, 360, 12):
            d.line([(vx, cy - 12), (vx, cy + 6)], fill=steel_hi, width=3)
        # Barrel + iconic triangular A-frame front sight + flash hider
        rrect(d, [366, cy - 11, 434, cy + 1], 3, steel_mid, INK, 5)
        poly(d, [(368, cy - 10), (380, cy - 34), (390, cy - 10)], black_gun, INK, 4)
        rrect(d, [424, cy - 13, 444, cy + 3], 3, black_gun, INK, 5)
        return img, (194, cy + 26), (324, cy + 10), (448, cy - 5)

    elif weapon_id == "sniper":
        # Anti-Materiel .50 Cal Sniper Rifle (olive heavy chassis, giant scope, bipod, huge muzzle brake!)
        # Heavy stock with cheek rest
        rrect(d, [64, cy - 8, 166, cy + 28], 5, olive, INK, 6)
        rrect(d, [88, cy - 20, 152, cy - 6], 4, black_gun, INK, 5)
        rrect(d, [58, cy - 10, 72, cy + 30], 3, black_gun, INK, 5)
        # Pistol grip
        poly(d, [(172, cy + 12), (198, cy + 12), (186, cy + 54), (164, cy + 50)], black_gun, INK, 5)
        # Big box .50 cal magazine
        rrect(d, [224, cy + 12, 274, cy + 56], 4, steel_dark, INK, 5)
        # Heavy olive chassis receiver
        rrect(d, [164, cy - 20, 326, cy + 16], 5, olive, INK, 6)
        rrect(d, [186, cy - 14, 294, cy + 4], 3, olive_dark, INK, 4)
        # Bolt handle
        d.line([(204, cy - 6), (222, cy + 10)], fill=steel_hi, width=6)
        d.ellipse([216, cy + 4, 230, cy + 18], fill=steel_mid, outline=INK, width=4)
        # Folded bipod legs
        d.line([(310, cy + 16), (358, cy + 44)], fill=steel_dark, width=8)
        d.line([(310, cy + 16), (358, cy + 44)], fill=steel_hi, width=3)
        # Giant high-power scope with bright cyan lens
        d.rectangle([196, cy - 36, 208, cy - 18], fill=black_gun, outline=INK, width=3)
        d.rectangle([264, cy - 36, 276, cy - 18], fill=black_gun, outline=INK, width=3)
        rrect(d, [168, cy - 54, 292, cy - 30], 6, steel_dark, INK, 5)
        rrect(d, [282, cy - 60, 320, cy - 24], 6, steel_mid, INK, 5)
        d.ellipse([306, cy - 55, 319, cy - 29], fill=(82, 224, 250, 255), outline=INK, width=3)
        # Extra-long heavy barrel + chunky rectangular muzzle brake!
        rrect(d, [324, cy - 14, 466, cy + 2], 3, steel_mid, INK, 5)
        d.line([(330, cy - 10), (460, cy - 10)], fill=steel_hi, width=3)
        rrect(d, [462, cy - 22, 496, cy + 10], 4, black_gun, INK, 5)
        d.line([(474, cy - 16), (474, cy + 4)], fill=steel_hi, width=4)
        d.line([(486, cy - 16), (486, cy + 4)], fill=steel_hi, width=4)
        return img, (184, cy + 26), (308, cy + 14), (500, cy - 6)

    elif weapon_id == "flamethrower":
        # Industrial Incinerator Flamethrower (hazard fuel tank, perforated shroud, pilot flame!)
        # Rear brace stock
        rrect(d, [98, cy - 6, 174, cy + 20], 4, black_gun, INK, 5)
        # Grip
        poly(d, [(176, cy + 14), (204, cy + 14), (194, cy + 54), (168, cy + 50)], black_gun, INK, 5)
        # Pressurized hazard-rust fuel canister strapped underneath!
        rrect(d, [212, cy + 14, 368, cy + 62], 22, (182, 74, 32, 255), INK, 6)
        d.line([(228, cy + 24), (352, cy + 24)], fill=(224, 114, 56, 255), width=6)
        # Yellow hazard bands
        for bx in (244, 272, 300, 328):
            d.line([(bx, cy + 16), (bx - 10, cy + 60)], fill=(238, 192, 54, 255), width=7)
        # Brass pressure gauge on top
        d.ellipse([212, cy - 38, 244, cy - 6], fill=(214, 168, 56, 255), outline=INK, width=5)
        d.ellipse([220, cy - 30, 236, cy - 14], fill=(242, 236, 212, 255), outline=INK, width=2)
        d.line([(228, cy - 22), (234, cy - 28)], fill=(200, 36, 28, 255), width=3)
        # Main heavy barrel + perforated cooling shroud
        rrect(d, [168, cy - 22, 396, cy + 18], 7, steel_mid, INK, 6)
        d.line([(178, cy - 14), (386, cy - 14)], fill=steel_hi, width=4)
        for hx in range(256, 380, 22):
            d.ellipse([hx, cy - 10, hx + 12, cy + 6], fill=(22, 24, 26, 255), outline=INK, width=2)
        # Wide flamethrower nozzle + brass igniter rod + live glowing pilot flame!
        rrect(d, [394, cy - 18, 444, cy + 14], 4, steel_dark, INK, 5)
        d.line([(412, cy + 16), (452, cy + 26)], fill=(214, 168, 56, 255), width=6)
        poly(d, [
            (446, cy - 2), (470, cy - 20), (464, cy - 4), (484, cy + 4),
            (462, cy + 14), (446, cy + 8)
        ], (255, 134, 26, 255), INK, 4)
        poly(d, [(450, cy + 2), (466, cy - 6), (472, cy + 4), (456, cy + 8)], (255, 240, 132, 255), None, 0)
        return img, (186, cy + 28), (308, cy + 24), (462, cy - 2)

    else:  # rpg
        # Shoulder-mounted RPG-7 Launcher (flared rear cone, brown wood sleeve, olive conical warhead!)
        # Flared rear exhaust bell
        poly(d, [(44, cy - 22), (82, cy - 12), (82, cy + 12), (44, cy + 22)], steel_dark, INK, 6)
        # Main launch tube
        rrect(d, [80, cy - 12, 376, cy + 12], 4, steel_mid, INK, 5)
        d.line([(86, cy - 6), (370, cy - 6)], fill=steel_hi, width=4)
        # Wooden heatshield center sleeve
        rrect(d, [166, cy - 17, 294, cy + 17], 6, wood_base, INK, 6)
        d.line([(174, cy - 9), (286, cy - 9)], fill=wood_hi, width=5)
        # Dual vertical grips
        poly(d, [(216, cy + 16), (238, cy + 16), (230, cy + 56), (210, cy + 52)], black_gun, INK, 5)
        poly(d, [(296, cy + 12), (318, cy + 12), (312, cy + 48), (292, cy + 46)], black_gun, INK, 5)
        # Iconic olive-green conical warhead!
        poly(d, [
            (374, cy - 11), (416, cy - 32), (474, cy - 8), (474, cy + 8),
            (416, cy + 32), (374, cy + 11)
        ], olive, INK, 6)
        d.line([(388, cy - 8), (458, cy - 4)], fill=(124, 140, 88, 255), width=5)
        d.line([(416, cy - 28), (416, cy + 28)], fill=olive_dark, width=4)
        # Nose fuse
        rrect(d, [472, cy - 6, 488, cy + 6], 2, steel_dark, INK, 4)
        return img, (224, cy + 30), (306, cy + 26), (490, cy)


def draw_character_arm_with_weapon(char_id: str, weapon_id: str) -> tuple[Image.Image, dict]:
    """
    Composites a character-styled comic torso cover + arms + gripping hands onto the
    specified weapon rotated to the character's natural barrel angle, returning the
    trimmed 1x arm sprite and its exact metadata (ox, oy, muzzle, barrel_deg).
    """
    cfg = CHARACTERS[char_id]
    sx, sy = cfg["shoulder"]
    barrel_deg = 14.0 if weapon_id != "rpg" else 16.0
    rad = math.radians(barrel_deg)

    # Full-character 2x workspace (560x680 -> 280x340 at 1x)
    CW, CH = 640, 680
    canvas = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)

    S = 2  # 2x supersampling
    sh_x, sh_y = sx * S, sy * S

    # 1. Clean torso vest/jacket patch (blends seamlessly with clean body sprites)
    chest_left = sh_x - 28
    chest_right = sh_x + 76 if char_id == "rex" else (sh_x + 70 if char_id == "dax" else sh_x + 64)
    chest_top = sh_y - 18
    chest_bot = sh_y + 106
    poly(d, [
        (chest_left + 8, chest_top),
        (chest_right - 4, chest_top + 6),
        (chest_right + 2, chest_bot - 12),
        (chest_left + 4, chest_bot),
    ], cfg["vest_base"], None, 0)
    if char_id == "rex":
        poly(d, [
            (sh_x + 14, chest_top + 2), (sh_x + 32, chest_top + 4),
            (sh_x + 26, chest_bot - 18), (sh_x + 8, chest_bot - 22)
        ], cfg["strap_col"], INK, 4)

    # 2. Render and place the rotated weapon sprite anchored to shoulder/chest
    wpn_h, trig_h, fore_h, muz_h = draw_weapon_horizontal(weapon_id)
    w_scale = {
        "pistol": 0.72,
        "smg": 0.88,
        "shotgun": 0.96,
        "rifle": 0.98,
        "assault_rifle": 0.96,
        "sniper": 1.00,
        "flamethrower": 0.94,
        "rpg": 1.04,
    }[weapon_id]
    nw = int(round(wpn_h.width * w_scale))
    nh = int(round(wpn_h.height * w_scale))
    wpn_s = wpn_h.resize((nw, nh), Image.Resampling.LANCZOS)

    # Rotate clockwise by barrel_deg (PIL rotates CCW for positive angles -> use -barrel_deg)
    wpn_rot = wpn_s.rotate(-barrel_deg, resample=Image.Resampling.BICUBIC, expand=True)

    # Helper to map a point from wpn_h coords -> rotated image coords
    cx_s, cy_s = nw * 0.5, nh * 0.5
    rcx, rcy = wpn_rot.width * 0.5, wpn_rot.height * 0.5

    def map_pt(pt_h):
        px = pt_h[0] * w_scale - cx_s
        py = pt_h[1] * w_scale - cy_s
        rx = px * math.cos(rad) - py * math.sin(rad) + rcx
        ry = px * math.sin(rad) + py * math.cos(rad) + rcy
        return rx, ry

    trig_r = map_pt(trig_h)
    fore_r = map_pt(fore_h)
    muz_r = map_pt(muz_h)

    # Target position of trigger grip relative to character shoulder (in 2x coords)
    if weapon_id == "pistol":
        target_trig = (sh_x + 150, sh_y + 18)
    elif weapon_id == "rpg":
        target_trig = (sh_x + 88, sh_y - 2)
    else:
        target_trig = (sh_x + 84, sh_y + 44)

    paste_x = int(round(target_trig[0] - trig_r[0]))
    paste_y = int(round(target_trig[1] - trig_r[1]))

    trig_c = (paste_x + trig_r[0], paste_y + trig_r[1])
    fore_c = (paste_x + fore_r[0], paste_y + fore_r[1])
    muz_c = (paste_x + muz_r[0], paste_y + muz_r[1])

    mounts_1x = {}
    for m_key, m_pt in HORIZONTAL_MOUNTS[weapon_id].items():
        mr = map_pt(m_pt)
        mounts_1x[m_key] = [round((paste_x + mr[0]) / 2.0, 1), round((paste_y + mr[1]) / 2.0, 1)]

    # 3. Back / Support arm reaching across chest to forend grip (drawn BEHIND weapon)
    far_sh = (sh_x + 68, sh_y + 16)
    if weapon_id != "pistol":
        d.line([far_sh, (fore_c[0] - 8, fore_c[1] + 10)], fill=INK, width=42)
        d.line([far_sh, (fore_c[0] - 8, fore_c[1] + 10)], fill=cfg["sleeve_shadow"], width=32)

    # 4. Paste the weapon!
    canvas.alpha_composite(wpn_rot, (paste_x, paste_y))

    # 5. Front / Trigger arm as ONE smooth organic comic sleeve/bicep (no doll joint rings!)
    elbow = (sh_x - 8, sh_y + 66) if weapon_id != "pistol" else (sh_x + 56, sh_y + 38)
    # Draw outer ink silhouette first, then inner fill, then highlight — completely seamless!
    # Outer ink silhouette
    d.ellipse([sh_x - 32, sh_y - 22, sh_x + 26, sh_y + 36], fill=INK)
    d.line([(sh_x - 4, sh_y + 6), elbow], fill=INK, width=50)
    d.ellipse([elbow[0] - 25, elbow[1] - 25, elbow[0] + 25, elbow[1] + 25], fill=INK)
    d.line([elbow, trig_c], fill=INK, width=42)
    # Inner fill (smooth single piece)
    d.ellipse([sh_x - 26, sh_y - 16, sh_x + 20, sh_y + 30], fill=cfg["sleeve_base"])
    d.line([(sh_x - 4, sh_y + 6), elbow], fill=cfg["sleeve_base"], width=38)
    d.ellipse([elbow[0] - 19, elbow[1] - 19, elbow[0] + 19, elbow[1] + 19], fill=cfg["sleeve_base"])
    d.line([elbow, trig_c], fill=cfg["sleeve_base"], width=30)
    # Subtle cel-shade highlight & underside shadow crease
    d.line([(sh_x + 4, sh_y + 4), (elbow[0] + 5, elbow[1] - 6)], fill=cfg["sleeve_hi"], width=9)
    d.line([(elbow[0] + 6, elbow[1] - 6), (trig_c[0] - 6, trig_c[1] - 7)], fill=cfg["sleeve_hi"], width=7)
    d.line([(sh_x - 14, sh_y + 18), (elbow[0] - 10, elbow[1] + 8)], fill=cfg["sleeve_shadow"], width=8)
    # Jacket cuff crease at wrist for clothed characters
    if not cfg["bare_arms"]:
        d.line([(trig_c[0] - 22, trig_c[1] - 13), (trig_c[0] - 18, trig_c[1] + 13)], fill=INK, width=4)

    # Dax's forearm tattoo detail!
    if cfg["bare_arms"]:
        for t_i in range(4):
            u = 0.25 + t_i * 0.16
            tx = elbow[0] + (trig_c[0] - elbow[0]) * u
            ty = elbow[1] + (trig_c[1] - elbow[1]) * u
            d.line([(tx - 4, ty - 7), (tx + 5, ty + 7)], fill=(58, 66, 72, 145), width=3)

    # 6. Trigger hand & support hand gripping the weapon!
    # Trigger hand
    rrect(d, [trig_c[0] - 18, trig_c[1] - 14, trig_c[0] + 20, trig_c[1] + 16], 9, cfg["hand_base"], INK, 5)
    # Trigger finger
    d.line([(trig_c[0] + 6, trig_c[1] - 2), (trig_c[0] + 22, trig_c[1] - 2)], fill=cfg["hand_shadow"], width=6)
    # Support hand cradling forend
    rrect(d, [fore_c[0] - 18, fore_c[1] - 10, fore_c[0] + 20, fore_c[1] + 16], 8, cfg["hand_base"], INK, 5)
    for fx in (-8, 0, 8):
        d.line([(fore_c[0] + fx, fore_c[1] - 6), (fore_c[0] + fx, fore_c[1] + 12)], fill=cfg["hand_shadow"], width=3)

    # Downsample 2x -> 1x with LANCZOS for crisp anti-aliased comic ink!
    img_1x = canvas.resize((CW // 2, CH // 2), Image.Resampling.LANCZOS)
    bbox = img_1x.getbbox()
    if bbox is None:
        bbox = (0, 0, 10, 10)
    ox, oy, x2, y2 = bbox
    cropped = img_1x.crop(bbox)
    meta = {
        "base_rig": cfg["base_rig"],
        "arm_path": f"res://assets/wto/survivor_rig/arms/{char_id}_{weapon_id}.png",
        "ox": ox,
        "oy": oy,
        "w": x2 - ox,
        "h": y2 - oy,
        "muzzle": [round(muz_c[0] / 2.0, 1), round(muz_c[1] / 2.0, 1)],
        "barrel_deg": barrel_deg,
        "mounts": mounts_1x,
    }
    return cropped, meta


def clean_mia_body_stock():
    """Removes the tiny stray brown rifle-butt corner on mia_rifle/body.png so Mia's shoulder is clean with any weapon."""
    p = RIG_DIR / "mia_rifle" / "body.png"
    if not p.exists():
        return
    im = Image.open(p).convert("RGBA")
    px = im.load()
    w, h = im.size
    # The tiny brown stock tip sits at roughly x=30..58, y=72..92 on mia's body.png;
    # paint over brownish stock pixels there with Mia's olive jacket/scarf tone.
    olive_fill = (84, 90, 58, 255)
    for y in range(68, min(98, h)):
        for x in range(28, min(68, w)):
            r, g, b, a = px[x, y]
            if a > 120 and r > g + 18 and r > b + 28 and r > 75:
                px[x, y] = olive_fill
    im.save(p)


def build_ui_weapon_icons():
    """Exports matching crisp comic 2D icons for all 8 weapons in assets/ui/weapons/
    and records normalized [0..1] attachment mount points in weapon_ui_mounts.json."""
    UI_WEAPONS_DIR.mkdir(parents=True, exist_ok=True)
    ui_mounts = {}
    for wid in WEAPONS:
        wpn, _, _, _ = draw_weapon_horizontal(wid)
        bbox = wpn.getbbox()
        if bbox:
            pad = 14
            box = (
                max(0, bbox[0] - pad),
                max(0, bbox[1] - pad),
                min(wpn.width, bbox[2] + pad),
                min(wpn.height, bbox[3] + pad),
            )
            crop = wpn.crop(box)
        else:
            box = (0, 0, wpn.width, wpn.height)
            crop = wpn
        # Fit neatly centered onto 320x180 transparent canvas
        out = Image.new("RGBA", (320, 180), (0, 0, 0, 0))
        scale = min(296.0 / max(1, crop.width), 156.0 / max(1, crop.height))
        rw = max(1, int(round(crop.width * scale)))
        rh = max(1, int(round(crop.height * scale)))
        rs = crop.resize((rw, rh), Image.Resampling.LANCZOS)
        off_x = (320 - rw) // 2
        off_y = (180 - rh) // 2
        out.alpha_composite(rs, (off_x, off_y))
        out.save(UI_WEAPONS_DIR / f"{wid}.png")

        # Map each horizontal mount point into normalized [0..1, 0..1] of the 320x180 UI texture
        w_m = {"scale": round(scale, 4)}
        for m_key, m_pt in HORIZONTAL_MOUNTS[wid].items():
            ux = (off_x + (m_pt[0] - box[0]) * scale) / 320.0
            uy = (off_y + (m_pt[1] - box[1]) * scale) / 180.0
            w_m[m_key] = [round(ux, 4), round(uy, 4)]
        ui_mounts[wid] = w_m
    UI_MOUNTS_PATH.write_text(json.dumps(ui_mounts, indent=2), encoding="utf-8")


def build_clean_bodies(rig_meta: dict):
    """Creates clean torso body PNGs without stray blurred right-side weapon stubs for non-native weapons."""
    bodies_dir = RIG_DIR / "bodies"
    bodies_dir.mkdir(parents=True, exist_ok=True)
    # Right-edge crop limit in local body.png coordinates below neck/head (y >= 72)
    # so the outstretched arm/gun blur stub on the right side is cleanly removed.
    cut_limits = {
        "rex": ("rex_pistol", 104, 72),
        "dax": ("dax_smg", 88, 70),
        "mia": ("mia_rifle", 84, 72),
    }
    for cid, (base_key, max_x, min_y) in cut_limits.items():
        src = RIG_DIR / base_key / "body.png"
        im = Image.open(src).convert("RGBA")
        px = im.load()
        w, h = im.size
        for y in range(min_y, h):
            for x in range(max_x, w):
                px[x, y] = (0, 0, 0, 0)
        # Also clean stray brown rifle butt on Mia's shoulder
        if cid == "mia":
            olive_fill = (84, 90, 58, 255)
            for y in range(66, min(102, h)):
                for x in range(26, min(72, w)):
                    r, g, b, a = px[x, y]
                    if a > 120 and r > g + 15 and r > b + 24 and r > 70:
                        px[x, y] = olive_fill
        im.save(bodies_dir / f"{cid}_body.png")


def build_contact_sheet(rig_meta: dict, arms_meta: dict):
    """Renders a 3-row x 8-col preview of every character holding every weapon."""
    cell_w, cell_h = 240, 260
    sheet = Image.new("RGBA", (cell_w * len(WEAPONS), cell_h * 3), (38, 34, 30, 255))
    draw = ImageDraw.Draw(sheet)
    chars = ["rex", "dax", "mia"]
    for r_i, cid in enumerate(chars):
        for c_i, wid in enumerate(WEAPONS):
            key = f"{cid}_{wid}"
            am = arms_meta[key]
            base_key = am["base_rig"]
            bm = rig_meta[base_key]
            comp = Image.new("RGBA", (320, 340), (0, 0, 0, 0))
            parts = bm["parts"]
            for pname in ["thigh_back", "shin_back", "thigh_front", "shin_front"]:
                p_img = Image.open(RIG_DIR / base_key / f"{pname}.png").convert("RGBA")
                pm = parts[pname]
                comp.alpha_composite(p_img, (int(pm["ox"]), int(pm["oy"])))
            body_rel = am.get("body_path", f"res://assets/wto/survivor_rig/{base_key}/body.png").replace("res://", "")
            b_img = Image.open(ROOT / body_rel).convert("RGBA")
            bm_p = parts["body"]
            comp.alpha_composite(b_img, (int(bm_p["ox"]), int(bm_p["oy"])))
            arm_rel = am["arm_path"].replace("res://", "")
            arm_img = Image.open(ROOT / arm_rel).convert("RGBA")
            comp.alpha_composite(arm_img, (int(am["ox"]), int(am["oy"])))
            cd = ImageDraw.Draw(comp)
            mx, my = am["muzzle"]
            cd.ellipse([mx - 4, my - 4, mx + 4, my + 4], fill=(255, 60, 40, 255))
            sc = min((cell_w - 16) / 320.0, (cell_h - 32) / 340.0)
            rs = comp.resize((int(320 * sc), int(340 * sc)), Image.Resampling.LANCZOS)
            x0, y0 = c_i * cell_w, r_i * cell_h
            sheet.alpha_composite(rs, (x0 + (cell_w - rs.width) // 2, y0 + 24))
            draw.rectangle([x0, y0, x0 + cell_w - 1, y0 + cell_h - 1], outline=(78, 70, 62, 255), width=1)
            draw.text((x0 + 8, y0 + 6), f"{cid.upper()} · {wid}", fill=(240, 206, 120, 255))
    SHEET_PATH.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(SHEET_PATH)


def main():
    ARMS_DIR.mkdir(parents=True, exist_ok=True)
    rig_meta = json.loads(RIG_META_PATH.read_text(encoding="utf-8"))
    build_clean_bodies(rig_meta)
    build_ui_weapon_icons()

    arms_meta = {}
    for cid in ["rex", "dax", "mia"]:
        for wid in WEAPONS:
            key = f"{cid}_{wid}"
            if (cid, wid) in NATIVE_EXACT:
                native_key = NATIVE_EXACT[(cid, wid)]
                nm = rig_meta[native_key]
                wp = nm["parts"]["weapon_arm"]
                arms_meta[key] = {
                    "base_rig": native_key,
                    "body_path": f"res://assets/wto/survivor_rig/{native_key}/body.png",
                    "arm_path": f"res://assets/wto/survivor_rig/{native_key}/weapon_arm.png",
                    "ox": wp["ox"],
                    "oy": wp["oy"],
                    "w": wp["w"],
                    "h": wp["h"],
                    "muzzle": nm["muzzle"],
                    "barrel_deg": nm["barrel_deg"],
                    "mounts": NATIVE_MOUNTS[native_key],
                }
            else:
                img, meta = draw_character_arm_with_weapon(cid, wid)
                meta["body_path"] = f"res://assets/wto/survivor_rig/bodies/{cid}_body.png"
                img.save(ARMS_DIR / f"{key}.png")
                arms_meta[key] = meta

    OUT_META_PATH.write_text(json.dumps(arms_meta, indent=2), encoding="utf-8")
    build_contact_sheet(rig_meta, arms_meta)
    print(f"Built {len(arms_meta)} character-weapon arms -> {OUT_META_PATH}")
    print(f"Contact sheet -> {SHEET_PATH}")


if __name__ == "__main__":
    main()
