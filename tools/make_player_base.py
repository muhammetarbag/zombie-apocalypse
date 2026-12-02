#!/usr/bin/env python3
"""Clean protruding rifle barrel, sights, and magazine from player.png -> assets/sprites/player_base.png."""

from pathlib import Path
import numpy as np
from PIL import Image


def inpaint_sleeve_notch(arr: np.ndarray, mask: np.ndarray) -> None:
    """Fill small sleeve area behind the removed magazine using nearby opaque jacket pixels."""
    h, w, _ = arr.shape
    ys, xs = np.where(mask)
    if len(ys) == 0:
        return
    # Source pixels: opaque pixels in the sleeve neighborhood that are NOT erased
    for y, x in zip(ys, xs):
        # Sample from a small window below/around the notch
        y0, y1 = max(0, y - 4), min(h, y + 14)
        x0, x1 = max(0, x - 12), min(w, x + 12)
        patch = arr[y0:y1, x0:x1]
        valid = patch[:, :, 3] > 200
        if np.any(valid):
            # Prefer pixels below the notch (jacket sleeve)
            py, px = np.where(valid)
            gy = py + y0
            gx = px + x0
            dist2 = (gy - (y + 3)) ** 2 + (gx - x) ** 2 + 0.5
            weights = 1.0 / dist2
            weights /= weights.sum()
            rgb = np.sum(patch[py, px, :3].astype(np.float32) * weights[:, None], axis=0)
            arr[y, x, :3] = np.clip(rgb, 0, 255).astype(np.uint8)
            arr[y, x, 3] = 255


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    src_path = root / "player.png"
    dst_path = root / "assets" / "sprites" / "player_base.png"
    dst_path.parent.mkdir(parents=True, exist_ok=True)

    im = Image.open(src_path).convert("RGBA")
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape

    yy, xx = np.mgrid[0:h, 0:w]
    erase = np.zeros((h, w), dtype=bool)

    # 1. Protruding rifle barrel & front sight to the right of the front hand (x >= 295, y < 105)
    erase |= (xx >= 295) & (yy < 105)

    # 2. Front sight & top handguard rail above the front hand fingers (x: 245..295, y: 50..76)
    erase |= (xx >= 245) & (xx < 295) & (yy >= 50) & (yy < 76)

    # 3. Rear sight sticking up behind receiver (x: 175..208, y: 50..67)
    erase |= (xx >= 175) & (xx <= 208) & (yy >= 50) & (yy < 67)

    # 4. Magazine & magwell hanging in front of chest / between arms
    mag_mask = (
        (xx >= 206)
        & (yy >= 92)
        & (yy <= 143)
        & (xx <= 236 + np.clip((yy - 110) * 0.22, 0, 8))
    )
    mag_mask |= (xx >= 200) & (xx < 206) & (yy >= 92) & (yy <= 112)
    erase |= mag_mask

    # Identify where the removed magazine overlapped the front sleeve (y >= 125, x: 206..244)
    sleeve_top = 132.0 - np.clip((xx - 215) * 0.45, -4, 14)
    sleeve_overlap = mag_mask & (yy >= sleeve_top) & (arr[:, :, 3] > 128)

    # Erase all target pixels first
    arr[erase] = [0, 0, 0, 0]

    # Restore sleeve continuity where the magazine overlapped the jacket sleeve
    inpaint_sleeve_notch(arr, sleeve_overlap)

    out = Image.fromarray(arr, mode="RGBA")
    out.save(dst_path)
    print(f"Saved {dst_path} ({w}x{h}, erased {int(erase.sum())} px, inpainted {int(sleeve_overlap.sum())} px)")


if __name__ == "__main__":
    main()
