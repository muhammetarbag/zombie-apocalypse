#!/usr/bin/env python3
"""
Generate smooth, artifact-free horizontal sprite animation sheets for:
  - 5 zombies (8 frames each: 0..5 cyclic walk/run, 6..7 barricade attack lunge)
  - 1 player  (4 frames: 0 idle, 1..3 stepping walk with fixed shoulder height)
  - preview_anim.png (all 6 sheets on a dark background)

Uses premultiplied-alpha inverse bilinear warping and soft-feathered
torso / front-leg / back-leg / arm-head spatial weights (no hard cuts).
"""

from __future__ import annotations

import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "sprites" / "anim"

ZOMBIE_CONFIGS = {
    "walker": {
        "file": "zombie_walker.png",
        "hip_y": 312,
        "knee_y": 410,
        "shoulder_y": 135,
        "head_y": 85,
        "leg_x_range": (0, 373),
        "stride_deg": 14.0,
        "knee_deg": 16.0,
        "foot_lift": 14.0,
        "bob_amp": 4.5,
        "lean_base": -1.5,
        "lean_amp": 3.5,
        "arm_sway": 14.0,
        "head_bob": 5.0,
        "attack_lunge_x": -34.0,
        "attack_arm_lift": -32.0,
        "attack_lean": -11.0,
    },
    "runner": {
        "file": "zombie_runner.png",
        "hip_y": 284,
        "knee_y": 392,
        "shoulder_y": 115,
        "head_y": 75,
        "leg_x_range": (0, 500),
        "stride_deg": 21.0,
        "knee_deg": 24.0,
        "foot_lift": 20.0,
        "bob_amp": 6.0,
        "lean_base": -5.5,
        "lean_amp": 5.0,
        "arm_sway": 22.0,
        "head_bob": 6.5,
        "attack_lunge_x": -44.0,
        "attack_arm_lift": -38.0,
        "attack_lean": -15.0,
    },
    "brute": {
        "file": "zombie_brute.png",
        "hip_y": 324,
        "knee_y": 418,
        "shoulder_y": 135,
        "head_y": 75,
        "leg_x_range": (40, 364),
        "stride_deg": 11.5,
        "knee_deg": 12.0,
        "foot_lift": 12.0,
        "bob_amp": 7.5,
        "lean_base": -1.0,
        "lean_amp": 4.5,
        "arm_sway": 15.0,
        "head_bob": 4.0,
        "attack_lunge_x": -32.0,
        "attack_arm_lift": -36.0,
        "attack_lean": -12.0,
    },
    "spitter": {
        "file": "zombie_spitter.png",
        "hip_y": 318,
        "knee_y": 412,
        "shoulder_y": 145,
        "head_y": 95,
        "leg_x_range": (0, 375),
        "stride_deg": 15.0,
        "knee_deg": 18.0,
        "foot_lift": 15.0,
        "bob_amp": 5.0,
        "lean_base": -2.5,
        "lean_amp": 4.5,
        "arm_sway": 12.0,
        "head_bob": 8.0,
        "attack_lunge_x": -30.0,
        "attack_arm_lift": -24.0,
        "attack_lean": -13.0,
    },
    "bloater": {
        "file": "zombie_bloater.png",
        "hip_y": 366,
        "knee_y": 442,
        "shoulder_y": 155,
        "head_y": 80,
        "leg_x_range": (56, 345),
        "stride_deg": 9.5,
        "knee_deg": 10.0,
        "foot_lift": 10.0,
        "bob_amp": 7.0,
        "lean_base": -0.5,
        "lean_amp": 5.5,
        "arm_sway": 11.0,
        "head_bob": 4.0,
        "attack_lunge_x": -28.0,
        "attack_arm_lift": -26.0,
        "attack_lean": -10.0,
    },
}


def smoothstep(edge0: float, edge1: float, x: np.ndarray | float) -> np.ndarray | float:
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def to_premultiplied(rgba: np.ndarray) -> np.ndarray:
    f = rgba.astype(np.float32)
    a = f[..., 3:4] / 255.0
    rgb = f[..., :3] * a
    return np.concatenate([rgb, a], axis=-1)


def from_premultiplied(premul: np.ndarray) -> np.ndarray:
    a = np.clip(premul[..., 3:4], 0.0, 1.0)
    safe_a = np.where(a > 1e-4, a, 1.0)
    rgb = np.where(a > 1e-4, premul[..., :3] / safe_a, 0.0)
    out = np.empty((*premul.shape[:2], 4), dtype=np.uint8)
    out[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
    out[..., 3] = np.clip(np.round(a[..., 0] * 255.0), 0, 255).astype(np.uint8)
    return out


def bilinear_sample_premul(src_premul: np.ndarray, sx: np.ndarray, sy: np.ndarray) -> np.ndarray:
    h, w, _ = src_premul.shape
    x0 = np.floor(sx).astype(np.int32)
    y0 = np.floor(sy).astype(np.int32)
    x1 = x0 + 1
    y1 = y0 + 1

    fx = (sx - x0)[..., None]
    fy = (sy - y0)[..., None]

    def sample_clamped(ix: np.ndarray, iy: np.ndarray) -> np.ndarray:
        valid = (ix >= 0) & (ix < w) & (iy >= 0) & (iy < h)
        cx = np.clip(ix, 0, w - 1)
        cy = np.clip(iy, 0, h - 1)
        vals = src_premul[cy, cx]
        return np.where(valid[..., None], vals, 0.0)

    v00 = sample_clamped(x0, y0)
    v10 = sample_clamped(x1, y0)
    v01 = sample_clamped(x0, y1)
    v11 = sample_clamped(x1, y1)

    top = v00 * (1.0 - fx) + v10 * fx
    bot = v01 * (1.0 - fx) + v11 * fx
    return top * (1.0 - fy) + bot * fy


def analyze_legs(alpha: np.ndarray, hip_y: int, leg_x_range: tuple[int, int]) -> dict:
    """
    Find smooth dividing curve x_split(y) between left and right legs,
    plus hip/knee pivot X positions for both legs.
    """
    h, w = alpha.shape
    mask = alpha > 25
    lx_min, lx_max = leg_x_range

    split_xs = np.zeros(h, dtype=np.float32)
    left_centers = []
    right_centers = []

    default_mid = 0.5 * (lx_min + lx_max)
    last_split = default_mid

    for y in range(h):
        if y < hip_y - 10:
            split_xs[y] = default_mid
            continue
        xs = np.where(mask[y, lx_min:lx_max])[0] + lx_min
        if len(xs) < 4:
            split_xs[y] = last_split
            continue
        diffs = np.diff(xs)
        gap_idx = int(np.argmax(diffs))
        if diffs[gap_idx] >= 6:
            mid = 0.5 * (xs[gap_idx] + xs[gap_idx + 1])
            last_split = mid
            split_xs[y] = mid
            if hip_y + 10 <= y <= hip_y + 70:
                left_centers.append(0.5 * (xs[0] + xs[gap_idx]))
                right_centers.append(0.5 * (xs[gap_idx + 1] + xs[-1]))
        else:
            split_xs[y] = last_split

    # Smooth split_xs vertically so there are no row-to-row jumps
    kernel = np.ones(25, dtype=np.float32) / 25.0
    pad = 12
    padded = np.pad(split_xs, (pad, pad), mode="edge")
    split_smooth = np.convolve(padded, kernel, mode="valid")

    hip_lx = float(np.mean(left_centers)) if left_centers else default_mid - 45.0
    hip_rx = float(np.mean(right_centers)) if right_centers else default_mid + 45.0
    hip_cx = 0.5 * (hip_lx + hip_rx)

    return {
        "split_x": split_smooth,
        "hip_lx": hip_lx,
        "hip_rx": hip_rx,
        "hip_cx": hip_cx,
    }


def build_layer_masks(
    h: int,
    w: int,
    hip_y: int,
    split_x: np.ndarray,
    leg_x_range: tuple[int, int],
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """
    Create 3 smooth, partition-of-unity spatial masks:
      w_upper, w_leg_l, w_leg_r  (sum == 1.0 everywhere)
    Arms hanging outside leg_x_range stay in w_upper.
    """
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    # Smooth vertical transition at hip_y (±20px)
    v_leg = smoothstep(hip_y - 20.0, hip_y + 20.0, yy)

    # Keep hanging arms outside leg_x_range in upper layer
    lx0, lx1 = leg_x_range
    h_in_left = smoothstep(lx0 - 12.0, lx0 + 12.0, xx)
    h_in_right = 1.0 - smoothstep(lx1 - 12.0, lx1 + 12.0, xx)
    in_leg_box = v_leg * h_in_left * h_in_right

    w_upper = 1.0 - in_leg_box
    sx_2d = split_x[:, None]
    w_right_frac = smoothstep(sx_2d - 10.0, sx_2d + 10.0, xx)
    w_leg_l = in_leg_box * (1.0 - w_right_frac)
    w_leg_r = in_leg_box * w_right_frac
    return w_upper, w_leg_l, w_leg_r


def rotate_inv(
    x: np.ndarray,
    y: np.ndarray,
    px: float,
    py: float,
    angle_deg: np.ndarray | float,
) -> tuple[np.ndarray, np.ndarray]:
    """Inverse rotation (maps target coords back to source coords)."""
    rad = np.deg2rad(-angle_deg)
    c = np.cos(rad)
    s = np.sin(rad)
    dx = x - px
    dy = y - py
    return px + dx * c - dy * s, py + dx * s + dy * c


def warp_leg_layer(
    leg_premul: np.ndarray,
    out_h: int,
    out_w: int,
    pad_x: int,
    hip_x: float,
    hip_y: float,
    knee_y: float,
    pelvis_dx: float,
    pelvis_dy: float,
    thigh_deg: float,
    knee_deg: float,
    foot_lift: float,
) -> np.ndarray:
    """Inverse bilinear warp of a single leg layer with hip + knee + foot lift."""
    yy, xx = np.mgrid[0:out_h, 0:out_w].astype(np.float32)

    # Shift to source coordinate frame (before pelvis translation)
    sx = xx - pad_x - pelvis_dx
    sy = yy - pelvis_dy

    # Smooth hip weight: 0 above hip_y-18, ramping to 1 below hip_y+18
    w_hip = smoothstep(hip_y - 18.0, hip_y + 18.0, sy)
    # Smooth knee weight: 0 above knee_y-22, ramping to 1 below knee_y+22
    w_knee = smoothstep(knee_y - 22.0, knee_y + 22.0, sy)
    # Foot lift weight: concentrated near ankle/foot
    w_foot = smoothstep(knee_y + 10.0, 495.0, sy)

    # Undo foot lift first (in vertical direction)
    sy_lifted = sy + foot_lift * w_foot

    # Undo knee flexion around estimated knee position
    approx_kx = hip_x + (knee_y - hip_y) * math.sin(math.radians(thigh_deg)) * 0.65
    sx_k, sy_k = rotate_inv(sx, sy_lifted, approx_kx, knee_y, knee_deg * w_knee)

    # Undo thigh swing around hip
    sx_h, sy_h = rotate_inv(sx_k, sy_k, hip_x, hip_y, thigh_deg * w_hip)

    return bilinear_sample_premul(leg_premul, sx_h, sy_h)


def warp_upper_layer(
    upper_premul: np.ndarray,
    out_h: int,
    out_w: int,
    pad_x: int,
    hip_cx: float,
    hip_y: float,
    shoulder_y: float,
    head_y: float,
    pelvis_dx: float,
    pelvis_dy: float,
    torso_lean_deg: float,
    arm_reach_dx: float,
    arm_lift_dy: float,
    head_tilt_deg: float,
    facing_left: bool = True,
) -> np.ndarray:
    """Inverse bilinear warp of torso, arms, and head with zero hard cuts."""
    yy, xx = np.mgrid[0:out_h, 0:out_w].astype(np.float32)

    sx = xx - pad_x - pelvis_dx
    sy = yy - pelvis_dy

    # Torso lean pivots softly from hip_y upward
    w_torso = smoothstep(hip_y + 24.0, shoulder_y, sy)
    sx_t, sy_t = rotate_inv(sx, sy, hip_cx, hip_y, torso_lean_deg * w_torso)

    # Arm forward reach / lift (stronger on the front/reaching side)
    if facing_left:
        w_arm_x = 1.0 - smoothstep(hip_cx - 90.0, hip_cx - 10.0, sx_t)
    else:
        w_arm_x = smoothstep(hip_cx + 10.0, hip_cx + 90.0, sx_t)
    w_arm_y = smoothstep(head_y + 5.0, shoulder_y + 25.0, sy_t) * (
        1.0 - smoothstep(hip_y - 25.0, hip_y + 20.0, sy_t)
    )
    w_arm = w_arm_x * w_arm_y

    sx_a = sx_t - arm_reach_dx * w_arm
    sy_a = sy_t - arm_lift_dy * w_arm

    # Head nod/tilt around neck/head pivot
    w_head = 1.0 - smoothstep(head_y - 10.0, shoulder_y + 12.0, sy_a)
    sx_f, sy_f = rotate_inv(sx_a, sy_a, hip_cx - (15.0 if facing_left else -15.0), shoulder_y, head_tilt_deg * w_head)

    return bilinear_sample_premul(upper_premul, sx_f, sy_f)


def composite_over(bg: np.ndarray, fg: np.ndarray) -> np.ndarray:
    """Premultiplied alpha 'fg over bg'."""
    fg_a = fg[..., 3:4]
    return fg + bg * (1.0 - fg_a)


def align_feet_to_bottom(rgba: np.ndarray, target_bottom: int = 511) -> np.ndarray:
    """Shift frame vertically so the lowest visible pixel sits on target_bottom."""
    ys = np.where(rgba[..., 3] > 20)[0]
    if len(ys) == 0:
        return rgba
    bottom = int(ys.max())
    shift = target_bottom - bottom
    if shift == 0:
        return rgba
    out = np.zeros_like(rgba)
    h = rgba.shape[0]
    if shift > 0:
        out[shift:, :] = rgba[: h - shift, :]
    else:
        out[: h + shift, :] = rgba[-shift:, :]
    return out


def generate_zombie_sheet(name: str, cfg: dict) -> Path:
    src_path = ROOT / cfg["file"]
    src_im = Image.open(src_path).convert("RGBA")
    src_arr = np.array(src_im)
    h, w, _ = src_arr.shape
    assert h == 512, f"{src_path} expected height 512, got {h}"

    pad_x = 96
    cell_w = w + 2 * pad_x
    # Keep cell_w even
    if cell_w % 2 != 0:
        cell_w += 1

    info = analyze_legs(src_arr[..., 3], cfg["hip_y"], cfg["leg_x_range"])
    w_upper, w_leg_l, w_leg_r = build_layer_masks(
        h, w, cfg["hip_y"], info["split_x"], cfg["leg_x_range"]
    )

    src_premul = to_premultiplied(src_arr)
    upper_premul = src_premul * w_upper[..., None]
    leg_l_premul = src_premul * w_leg_l[..., None]
    leg_r_premul = src_premul * w_leg_r[..., None]

    frames: list[np.ndarray] = []

    for f_idx in range(8):
        if f_idx < 6:
            # 6-frame cyclic walk/run
            phase = 2.0 * math.pi * (f_idx / 6.0)
            s = math.sin(phase)
            c = math.cos(phase)

            l_thigh = cfg["stride_deg"] * s
            r_thigh = -cfg["stride_deg"] * s

            # Bend knee and lift foot during forward swing (s > 0 for left, s < 0 for right)
            l_fwd = max(0.0, s)
            r_fwd = max(0.0, -s)
            l_knee = cfg["knee_deg"] * l_fwd - 4.0 * max(0.0, -s)
            r_knee = cfg["knee_deg"] * r_fwd - 4.0 * max(0.0, s)
            l_lift = cfg["foot_lift"] * (l_fwd ** 1.1)
            r_lift = cfg["foot_lift"] * (r_fwd ** 1.1)

            pelvis_dx = 4.0 * c
            pelvis_dy = cfg["bob_amp"] * (0.5 - 0.5 * math.cos(2.0 * phase))
            torso_lean = cfg["lean_base"] + cfg["lean_amp"] * math.sin(phase + 0.4)
            arm_reach = -cfg["arm_sway"] * math.sin(phase + 0.3)
            arm_lift = -5.0 * math.cos(2.0 * phase)
            head_tilt = cfg["head_bob"] * math.sin(phase - 0.3)

            l_in_front = s >= 0.0
        elif f_idx == 6:
            # Attack wind-up / telegraph (pull back slightly, raise arms)
            l_thigh = -8.0
            r_thigh = 10.0
            l_knee = 10.0
            r_knee = 8.0
            l_lift = 4.0
            r_lift = 0.0
            pelvis_dx = 14.0
            pelvis_dy = 4.0
            torso_lean = 6.5
            arm_reach = 18.0
            arm_lift = cfg["attack_arm_lift"]
            head_tilt = 7.0
            l_in_front = True
        else:
            # Frame 7: Attack lunge / strike toward barricade (left -X)
            l_thigh = 18.0
            r_thigh = -17.0
            l_knee = 14.0
            r_knee = -4.0
            l_lift = 2.0
            r_lift = 0.0
            pelvis_dx = cfg["attack_lunge_x"]
            pelvis_dy = 7.0
            torso_lean = cfg["attack_lean"]
            arm_reach = -28.0
            arm_lift = 10.0
            head_tilt = -8.0
            l_in_front = True

        warped_upper = warp_upper_layer(
            upper_premul, h, cell_w, pad_x,
            info["hip_cx"], cfg["hip_y"], cfg["shoulder_y"], cfg["head_y"],
            pelvis_dx, pelvis_dy, torso_lean, arm_reach, arm_lift, head_tilt,
            facing_left=True,
        )
        warped_l = warp_leg_layer(
            leg_l_premul, h, cell_w, pad_x,
            info["hip_lx"], cfg["hip_y"], cfg["knee_y"],
            pelvis_dx, pelvis_dy, l_thigh, l_knee, l_lift,
        )
        warped_r = warp_leg_layer(
            leg_r_premul, h, cell_w, pad_x,
            info["hip_rx"], cfg["hip_y"], cfg["knee_y"],
            pelvis_dx, pelvis_dy, r_thigh, r_knee, r_lift,
        )

        # Composite back leg -> front leg -> upper torso/arms
        if l_in_front:
            comp = composite_over(warped_r, warped_l)
        else:
            comp = composite_over(warped_l, warped_r)
        comp = composite_over(comp, warped_upper)

        frame_rgba = from_premultiplied(comp)
        frame_rgba = align_feet_to_bottom(frame_rgba, 511)
        frames.append(frame_rgba)

    sheet = np.concatenate(frames, axis=1)
    out_path = OUT_DIR / f"zombie_{name}_sheet.png"
    Image.fromarray(sheet, mode="RGBA").save(out_path)
    return out_path


def generate_player_sheet() -> Path:
    src_path = ROOT / "player_base.png"
    src_im = Image.open(src_path).convert("RGBA")
    src_arr = np.array(src_im)
    h, w, _ = src_arr.shape
    assert h == 512, f"{src_path} expected height 512, got {h}"

    pad_x = 96
    cell_w = w + 2 * pad_x
    if cell_w % 2 != 0:
        cell_w += 1

    hip_y = 315
    knee_y = 415
    leg_x_range = (0, 260)

    info = analyze_legs(src_arr[..., 3], hip_y, leg_x_range)
    w_upper, w_leg_l, w_leg_r = build_layer_masks(
        h, w, hip_y, info["split_x"], leg_x_range
    )

    src_premul = to_premultiplied(src_arr)
    upper_premul = src_premul * w_upper[..., None]
    leg_l_premul = src_premul * w_leg_l[..., None]
    leg_r_premul = src_premul * w_leg_r[..., None]

    # 4 frames: 0=idle, 1=step A, 2=passing, 3=step B
    # Shoulder height stays fixed (pelvis_dy=0, torso_lean=0) for gun pivot consistency!
    poses = [
        # (l_thigh, r_thigh, l_knee, r_knee, l_lift, r_lift, l_front)
        (0.0, 0.0, 0.0, 0.0, 0.0, 0.0, True),
        (13.0, -12.0, 12.0, 0.0, 10.0, -10.0, True),
        (2.0, -2.0, 4.0, 4.0, 2.0, -4.0, True),
        (-12.0, 13.0, 0.0, 12.0, 0.0, 10.0, False),
    ]

    frames: list[np.ndarray] = []
    for l_thigh, r_thigh, l_knee, r_knee, l_lift, r_lift, l_front in poses:
        warped_upper = warp_upper_layer(
            upper_premul, h, cell_w, pad_x,
            info["hip_cx"], hip_y, 110.0, 50.0,
            pelvis_dx=0.0, pelvis_dy=0.0, torso_lean_deg=0.0,
            arm_reach_dx=0.0, arm_lift_dy=0.0, head_tilt_deg=0.0,
            facing_left=False,
        )
        warped_l = warp_leg_layer(
            leg_l_premul, h, cell_w, pad_x,
            info["hip_lx"], hip_y, knee_y,
            0.0, 0.0, l_thigh, l_knee, l_lift,
        )
        warped_r = warp_leg_layer(
            leg_r_premul, h, cell_w, pad_x,
            info["hip_rx"], hip_y, knee_y,
            0.0, 0.0, r_thigh, r_knee, r_lift,
        )

        if l_front:
            comp = composite_over(warped_r, warped_l)
        else:
            comp = composite_over(warped_l, warped_r)
        comp = composite_over(comp, warped_upper)

        frame_rgba = from_premultiplied(comp)
        # Keep stance foot planted at y=511 without shifting shoulder height
        frames.append(frame_rgba)

    sheet = np.concatenate(frames, axis=1)
    out_path = OUT_DIR / "player_walk_sheet.png"
    Image.fromarray(sheet, mode="RGBA").save(out_path)
    return out_path


def build_preview(sheet_paths: list[tuple[str, Path, int]]) -> Path:
    """Render all 6 sheets onto a dark slate background with frame grid & labels."""
    row_h = 220
    label_h = 28
    margin = 20
    target_max_w = 1800

    loaded = []
    max_scaled_w = 0
    for label, path, n_frames in sheet_paths:
        im = Image.open(path).convert("RGBA")
        scale = row_h / im.height
        sw = int(round(im.width * scale))
        if sw > target_max_w - 2 * margin:
            scale = (target_max_w - 2 * margin) / im.width
            sw = int(round(im.width * scale))
            sh = int(round(im.height * scale))
        else:
            sh = row_h
        resized = im.resize((sw, sh), Image.Resampling.LANCZOS)
        loaded.append((label, resized, n_frames, im.width, im.height))
        max_scaled_w = max(max_scaled_w, sw)

    canvas_w = max_scaled_w + 2 * margin
    canvas_h = margin + sum(label_h + im.height + margin for _, im, _, _, _ in loaded)
    canvas = Image.new("RGBA", (canvas_w, canvas_h), (20, 22, 28, 255))
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default()

    y = margin
    for label, im, n_frames, orig_w, orig_h in loaded:
        cell_orig = orig_w // n_frames
        text = f"{label}  ({orig_w}x{orig_h}, {n_frames} frames @ {cell_orig}x{orig_h})"
        draw.text((margin, y + 6), text, fill=(220, 226, 235, 255), font=font)
        y += label_h

        # Subtle dark card behind sheet
        draw.rectangle([margin - 2, y - 2, margin + im.width + 2, y + im.height + 2], fill=(32, 36, 44, 255), outline=(62, 68, 82, 255))
        canvas.alpha_composite(im, (margin, y))

        # Vertical frame dividers
        cw = im.width / n_frames
        for i in range(1, n_frames):
            gx = int(round(margin + i * cw))
            draw.line([(gx, y), (gx, y + im.height)], fill=(90, 105, 130, 140), width=1)
        y += im.height + margin

    out_path = ROOT / "preview_anim.png"
    canvas.save(out_path)
    return out_path


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    results: list[tuple[str, Path, int]] = []

    for name, cfg in ZOMBIE_CONFIGS.items():
        p = generate_zombie_sheet(name, cfg)
        results.append((f"zombie_{name}_sheet.png", p, 8))
        print(f"Generated {p}")

    p_player = generate_player_sheet()
    results.append(("player_walk_sheet.png", p_player, 4))
    print(f"Generated {p_player}")

    preview = build_preview(results)
    print(f"Generated {preview}")


if __name__ == "__main__":
    main()
