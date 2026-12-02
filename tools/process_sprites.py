#!/usr/bin/env python3
"""Process #FF00FF chroma-keyed character/zombie sprites into clean bottom-aligned RGBA PNGs."""

from __future__ import annotations

import argparse
from pathlib import Path
import sys

import numpy as np
from PIL import Image


def _flood_fill_edges(bg_candidate: np.ndarray) -> np.ndarray:
    """Return boolean mask of bg_candidate pixels connected to any image border."""
    h, w = bg_candidate.shape
    visited = np.zeros((h, w), dtype=bool)
    frontier = np.zeros((h, w), dtype=bool)

    frontier[0, :] = bg_candidate[0, :]
    frontier[-1, :] = bg_candidate[-1, :]
    frontier[:, 0] = bg_candidate[:, 0]
    frontier[:, -1] = bg_candidate[:, -1]
    visited |= frontier

    while frontier.any():
        nxt = np.zeros_like(frontier)
        nxt[1:, :] |= frontier[:-1, :]
        nxt[:-1, :] |= frontier[1:, :]
        nxt[:, 1:] |= frontier[:, :-1]
        nxt[:, :-1] |= frontier[:, 1:]
        frontier = nxt & bg_candidate & (~visited)
        visited |= frontier

    return visited


def _dilate_once(mask: np.ndarray) -> np.ndarray:
    """4-connected 1-pixel binary dilation."""
    out = mask.copy()
    out[1:, :] |= mask[:-1, :]
    out[:-1, :] |= mask[1:, :]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    return out


def remove_magenta_background(img: Image.Image) -> Image.Image:
    """Remove edge-connected magenta background, soften edges, and despill fringe."""
    rgba = np.array(img.convert("RGBA"), dtype=np.float32)
    r = rgba[:, :, 0]
    g = rgba[:, :, 1]
    b = rgba[:, :, 2]
    a = rgba[:, :, 3]

    # Detect magenta-dominant background pixels (#FF00FF and compressed variants)
    magenta_excess = np.minimum(r, b) - g
    bg_candidate = (
        (r > 110.0)
        & (b > 110.0)
        & (g < 120.0)
        & (magenta_excess > 50.0)
        & (np.abs(r - b) < 95.0)
    )

    bg_mask = _flood_fill_edges(bg_candidate)
    a[bg_mask] = 0.0

    # 2-pixel fringe adjacent to removed background
    ring1 = _dilate_once(bg_mask) & (~bg_mask)
    ring2 = _dilate_once(ring1) & (~bg_mask) & (~ring1)
    fringe = ring1 | ring2

    # Soften alpha on anti-aliased magenta fringe
    fringe_excess = np.maximum(0.0, magenta_excess)
    soft_factor_1 = np.clip(1.0 - (fringe_excess - 10.0) / 140.0, 0.0, 1.0)
    soft_factor_2 = np.clip(1.0 - (fringe_excess - 25.0) / 180.0, 0.0, 1.0)

    a[ring1] = np.where(fringe_excess[ring1] > 10.0, a[ring1] * soft_factor_1[ring1], a[ring1])
    a[ring2] = np.where(fringe_excess[ring2] > 25.0, a[ring2] * soft_factor_2[ring2], a[ring2])

    # Magenta despill on remaining edge pixels: clamp R and B relative to G
    spill = np.maximum(0.0, np.minimum(r, b) - g)
    despill_mask = fringe & (spill > 0.0)
    r[despill_mask] -= spill[despill_mask]
    b[despill_mask] -= spill[despill_mask]

    # Zero RGB on fully transparent pixels so Lanczos resampling cannot bleed magenta
    zero_alpha = a <= 1.0
    r[zero_alpha] = 0.0
    g[zero_alpha] = 0.0
    b[zero_alpha] = 0.0
    a[zero_alpha] = 0.0

    rgba[:, :, 0] = np.clip(r, 0.0, 255.0)
    rgba[:, :, 1] = np.clip(g, 0.0, 255.0)
    rgba[:, :, 2] = np.clip(b, 0.0, 255.0)
    rgba[:, :, 3] = np.clip(a, 0.0, 255.0)
    return Image.fromarray(rgba.astype(np.uint8), mode="RGBA")


def crop_and_align_bottom(img: Image.Image, target_height: int) -> Image.Image:
    """Crop to non-transparent alpha bbox and resize so feet rest on the bottom edge."""
    if target_height <= 0:
        raise ValueError(f"target_height must be positive, got {target_height}")

    arr = np.array(img, dtype=np.uint8)
    alpha = arr[:, :, 3]
    ys, xs = np.where(alpha > 8)
    if ys.size == 0 or xs.size == 0:
        raise ValueError("Image has no visible non-transparent pixels after background removal.")

    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    cropped = img.crop((x0, y0, x1, y1))

    cw, ch = cropped.size
    new_w = max(1, int(round(cw * (target_height / float(ch)))))
    resized = cropped.resize((new_w, target_height), Image.Resampling.LANCZOS)

    # Ensure feet touch bottom row cleanly with zero stray transparent RGB
    out_arr = np.array(resized, dtype=np.uint8)
    transparent = out_arr[:, :, 3] == 0
    out_arr[transparent, :3] = 0
    return Image.fromarray(out_arr, mode="RGBA")


def process_sprite(input_path: Path, output_path: Path, target_height: int = 512) -> Image.Image:
    """Load input image, strip magenta background, despill, crop, and save RGBA PNG."""
    with Image.open(input_path) as src:
        cleaned = remove_magenta_background(src)
    result = crop_and_align_bottom(cleaned, target_height)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    result.save(output_path, format="PNG")
    return result


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Clean #FF00FF chroma-keyed sprites into bottom-aligned RGBA PNGs."
    )
    parser.add_argument("input_img", type=Path, help="Input sprite image path")
    parser.add_argument("output_png", type=Path, help="Output RGBA PNG path")
    parser.add_argument("--height", type=int, default=512, help="Output height in pixels (default: 512)")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    result = process_sprite(args.input_img, args.output_png, args.height)
    print(f"Saved {args.output_png} ({result.size[0]}x{result.size[1]}, {result.mode})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
