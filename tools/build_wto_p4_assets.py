#!/usr/bin/env python3
"""Generate Phase 4 assets:
  1) Two geometry-locked 1920x1080 isometric battle biome plates aligned 1:1
     with IsoMath barricade/spawn coordinates:
       - assets/wto/diorama_battle_highway.jpg  (Biome 2: Abandoned Highway, Nights 6-10)
       - assets/wto/diorama_battle_city.jpg     (Biome 3: Ruined City Gate, Nights 11-15)
  2) Two seamless looping procedural combat music WAVs:
       - assets/sfx/battle_music.wav  (dark pulsing survival combat groove)
       - assets/sfx/boss_music.wav    (intense high-tempo industrial boss theme)
  3) Two crisp grunge trap icons:
       - assets/wto/icon_landmine.png
       - assets/wto/icon_spikes.png
"""

from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
WTO_DIR = ROOT / "assets" / "wto"
SFX_DIR = ROOT / "assets" / "sfx"

# Barricade diagonal in IsoMath: A=(265,675), B=(1140,190)
BAR_A = (265.0, 675.0)
BAR_B = (1140.0, 190.0)


def kill_zone_mask(w: int, h: int) -> np.ndarray:
    """Smooth mask (0..1) selecting the zombie kill-zone side (SE of barricade)."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ex, ey = BAR_B[0] - BAR_A[0], BAR_B[1] - BAR_A[1]
    el = math.hypot(ex, ey)
    # Normal pointing toward SE (positive dot with (820-265, 1005-675))
    nx, ny = -ey / el, ex / el
    if nx * (820.0 - 265.0) + ny * (1005.0 - 675.0) < 0:
        nx, ny = -nx, -ny
    dist = (xx - BAR_A[0]) * nx + (yy - BAR_A[1]) * ny
    return np.clip((dist - 12.0) / 55.0, 0.0, 1.0)


def build_biomes() -> None:
    base = Image.open(WTO_DIR / "diorama_battle_hd.jpg").convert("RGB")
    w, h = base.size
    arr = np.asarray(base, dtype=np.float32)
    kz = kill_zone_mask(w, h)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    # Preserve black hand-drawn ink outlines!
    ink = np.clip((lum - 24.0) / 36.0, 0.0, 1.0)

    # --- BIOME 2: ABANDONED HIGHWAY (cool slate asphalt + amber dust + dashed yellow road stripes) ---
    # Desaturate grassy/muddy kill zone into weathered slate highway concrete while keeping hand-drawn ink
    hw_r = lum * 0.90 + (r - lum) * 0.34 - 4.0
    hw_g = lum * 0.93 + (g - lum) * 0.32 - 2.0
    hw_b = lum * 1.02 + (b - lum) * 0.38 + 6.0
    # Slight cool dusk shift on the camp side too so whole plate feels cohesive
    camp_r = r * 0.90 + 4.0
    camp_g = g * 0.93 + 3.0
    camp_b = b * 1.04 + 6.0
    m = (kz * ink)[:, :, None]
    hw_rgb = np.stack([hw_r, hw_g, hw_b], axis=-1)
    camp_rgb = np.stack([camp_r, camp_g, camp_b], axis=-1)
    hw = camp_rgb * (1.0 - m) + hw_rgb * m
    hw_img = Image.fromarray(np.clip(hw, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")

    # Paint crisp perspective-aligned weathered yellow highway road stripes & skid marks in the kill zone
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    # Parallel road centerline along the isometric approach diagonal
    road_a = (470.0, 865.0)
    road_b = (1460.0, 315.0)
    for seg in range(7):
        t0 = seg / 7.0 + 0.02
        t1 = t0 + 0.085
        p0 = (road_a[0] + (road_b[0] - road_a[0]) * t0, road_a[1] + (road_b[1] - road_a[1]) * t0)
        p1 = (road_a[0] + (road_b[0] - road_a[0]) * t1, road_a[1] + (road_b[1] - road_a[1]) * t1)
        od.line([p0, p1], fill=(22, 20, 16, 150), width=16)
        od.line([p0, p1], fill=(214, 168, 52, 168), width=10)
    # Double shoulder white edge lines
    for off_x, off_y in [(-110, -145), (145, 190)]:
        sa = (road_a[0] + off_x, road_a[1] + off_y)
        sb = (road_b[0] + off_x, road_b[1] + off_y)
        od.line([sa, sb], fill=(195, 198, 204, 95), width=6)
    # Subtle burnt tire skid arcs
    od.line([(720, 670), (960, 560), (1180, 495)], fill=(18, 18, 20, 90), width=9)
    od.line([(738, 692), (978, 582), (1198, 517)], fill=(18, 18, 20, 82), width=9)
    hw_final = Image.alpha_composite(hw_img, ov).convert("RGB")
    hw_final.save(WTO_DIR / "diorama_battle_highway.jpg", quality=92, optimize=True)
    print("Built diorama_battle_highway.jpg")

    # --- BIOME 3: RUINED CITY GATE (dark burnt crimson-charcoal urban siege + scorch marks + embers) ---
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # Warm burning-city horizon glow coming from lower-right / far edge
    fire_glow = np.clip((xx / w) * 0.7 + (yy / h) * 0.55 - 0.38, 0.0, 1.0)
    ct_r = lum * 0.84 + (r - lum) * 0.25 + fire_glow * 46.0
    ct_g = lum * 0.68 + (g - lum) * 0.20 + fire_glow * 12.0
    ct_b = lum * 0.72 + (b - lum) * 0.26 + (1.0 - fire_glow) * 14.0
    c_camp_r = r * 0.78 + 10.0
    c_camp_g = g * 0.72 + 4.0
    c_camp_b = b * 0.82 + 12.0
    ct = np.stack([c_camp_r, c_camp_g, c_camp_b], axis=-1) * (1.0 - m) + np.stack([ct_r, ct_g, ct_b], axis=-1) * m
    ct_img = Image.fromarray(np.clip(ct, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")

    ov3 = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od3 = ImageDraw.Draw(ov3)
    # Urban crosswalk zebra stripes near the lower-right concrete slab
    for i in range(6):
        cx = 1040 + i * 52
        cy = 720 - i * 28
        od3.polygon(
            [(cx, cy), (cx + 76, cy + 44), (cx + 50, cy + 60), (cx - 26, cy + 16)],
            fill=(185, 178, 170, 92),
            outline=(18, 16, 16, 110),
        )
    # Soft blast scorch marks on the urban road
    scorch = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(scorch)
    for sx, sy, sr in [(890, 580, 56), (1320, 470, 68), (1080, 740, 48)]:
        sd.ellipse([sx - sr, sy - sr * 0.48, sx + sr, sy + sr * 0.48], fill=(14, 10, 10, 130))
        sd.ellipse([sx - sr * 0.45, sy - sr * 0.22, sx + sr * 0.45, sy + sr * 0.22], fill=(195, 58, 18, 65))
    scorch = scorch.filter(ImageFilter.GaussianBlur(radius=14.0))
    ov3 = Image.alpha_composite(ov3, scorch)
    ct_final = Image.alpha_composite(ct_img, ov3).convert("RGB")
    ct_final.save(WTO_DIR / "diorama_battle_city.jpg", quality=92, optimize=True)
    print("Built diorama_battle_city.jpg")


def build_trap_icons() -> None:
    # 1) Landmine icon (128x128)
    im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ink = (18, 18, 20, 255)
    d.ellipse([16, 46, 112, 102], fill=(56, 62, 52, 255), outline=ink, width=4)
    d.ellipse([24, 38, 104, 86], fill=(82, 90, 72, 255), outline=ink, width=4)
    d.ellipse([44, 48, 84, 72], fill=(48, 52, 54, 255), outline=ink, width=3)
    d.ellipse([54, 53, 74, 66], fill=(224, 48, 36, 255), outline=ink, width=2)
    d.ellipse([59, 56, 66, 60], fill=(255, 180, 140, 255))
    im.save(WTO_DIR / "icon_landmine.png", optimize=True)

    # 2) Spike Strip icon (128x128)
    im2 = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(im2)
    d2.polygon([(14, 78), (104, 34), (118, 48), (28, 92)], fill=(72, 76, 82, 255), outline=ink, width=4)
    for i in range(5):
        t = (i + 0.5) / 5.0
        bx = 22 + t * 84
        by = 82 - t * 40
        d2.polygon([(bx - 9, by + 2), (bx + 2, by - 26), (bx + 11, by - 4)], fill=(196, 204, 212, 255), outline=ink, width=3)
    im2.save(WTO_DIR / "icon_spikes.png", optimize=True)
    print("Built icon_landmine.png and icon_spikes.png")


def save_wav(path: Path, samples: np.ndarray, sr: int = 22050) -> None:
    s = np.clip(samples, -1.0, 1.0)
    pcm = (s * 32767.0).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())
    print(f"Wrote {path.name} ({len(pcm)/sr:.2f}s)")


def build_music() -> None:
    sr = 22050
    rng = np.random.default_rng(77)

    # 1) Battle Music: 8-bar seamless dark survival groove at 112 BPM (~17.14s? keep 4 bars = 8.57s compact & seamless!)
    bpm = 112.0
    beat_s = 60.0 / bpm
    total_beats = 16  # 4 bars of 4/4
    dur = total_beats * beat_s
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    mix = np.zeros(n, dtype=np.float32)

    # Dark minor bassline (D minor: D2, D2, F2, E2, C2, D2, Bb1, A1)
    bass_notes = [73.42, 73.42, 87.31, 82.41, 65.41, 73.42, 58.27, 55.00]
    step_s = beat_s * 0.5  # eighth notes
    for i in range(total_beats * 2):
        st = int(i * step_s * sr)
        ln = min(int(step_s * 0.92 * sr), n - st)
        if ln <= 0:
            continue
        lt = np.arange(ln, dtype=np.float32) / sr
        freq = bass_notes[(i // 4) % len(bass_notes)]
        if i % 2 == 1:
            freq *= 1.0
        env = np.exp(-lt * 6.5) * (1.0 - np.exp(-lt * 120.0))
        sig = (np.sin(2 * np.pi * freq * lt) * 0.65 + np.sin(2 * np.pi * freq * 2.0 * lt) * 0.25) * env
        mix[st:st + ln] += sig * 0.34

    # Kick on beats 0, 2, 2.5 + crisp industrial rim/snare on 1, 3 + dark hi-hat pulse
    for b in range(total_beats):
        # Kick
        if b % 4 in (0, 2):
            st = int(b * beat_s * sr)
            ln = min(int(0.18 * sr), n - st)
            lt = np.arange(ln, dtype=np.float32) / sr
            kick = np.sin(2 * np.pi * (105 * np.exp(-lt * 22.0) + 38.0) * lt) * np.exp(-lt * 14.0)
            mix[st:st + ln] += kick * 0.42
        # Snare
        if b % 2 == 1:
            st = int(b * beat_s * sr)
            ln = min(int(0.14 * sr), n - st)
            lt = np.arange(ln, dtype=np.float32) / sr
            sn = (rng.standard_normal(ln).astype(np.float32) * 0.6 + np.sin(2 * np.pi * 185 * lt) * 0.4) * np.exp(-lt * 24.0)
            mix[st:st + ln] += sn * 0.22
        # Eighth hi-hat
        for sub in (0.0, 0.5):
            st = int((b + sub) * beat_s * sr)
            ln = min(int(0.05 * sr), n - st)
            if ln > 0:
                lt = np.arange(ln, dtype=np.float32) / sr
                hh = rng.standard_normal(ln).astype(np.float32) * np.exp(-lt * 65.0)
                mix[st:st + ln] += hh * (0.08 if sub == 0.0 else 0.05)

    # Eerie minor pad drone (D3 + A3 + F3) seamless across exact loop boundary
    pad = (
        np.sin(2 * np.pi * (round(146.83 * dur) / dur) * t) * 0.10
        + np.sin(2 * np.pi * (round(220.00 * dur) / dur) * t) * 0.07
        + np.sin(2 * np.pi * (round(174.61 * dur) / dur) * t) * 0.06
    ) * (0.75 + 0.25 * np.sin(2 * np.pi * 2.0 * t / dur))
    mix += pad
    mix /= max(1.0, np.max(np.abs(mix))) * 1.15
    save_wav(SFX_DIR / "battle_music.wav", mix, sr)

    # 2) Boss Music: intense 142 BPM industrial assault loop (4 bars = 6.76s)
    bpm2 = 142.0
    beat2 = 60.0 / bpm2
    dur2 = 16 * beat2
    n2 = int(round(dur2 * sr))
    t2 = np.arange(n2, dtype=np.float32) / sr
    mix2 = np.zeros(n2, dtype=np.float32)

    boss_riff = [65.41, 65.41, 69.30, 65.41, 77.78, 65.41, 69.30, 58.27]  # C minor / Phrygian tension
    step2 = beat2 * 0.25  # driving 16ths!
    for i in range(16 * 4):
        st = int(i * step2 * sr)
        ln = min(int(step2 * 0.88 * sr), n2 - st)
        if ln <= 0:
            continue
        lt = np.arange(ln, dtype=np.float32) / sr
        freq = boss_riff[(i // 4) % len(boss_riff)]
        if i % 4 == 3:
            freq *= 2.0
        env = np.exp(-lt * 11.0)
        saw_ish = np.tanh((np.sin(2 * np.pi * freq * lt) + 0.55 * np.sin(2 * np.pi * freq * 2 * lt) + 0.3 * np.sin(2 * np.pi * freq * 3 * lt)) * 1.8)
        mix2[st:st + ln] += saw_ish * env * 0.34

    for b in range(16):
        # Heavy four-on-the-floor kick
        st = int(b * beat2 * sr)
        ln = min(int(0.16 * sr), n2 - st)
        lt = np.arange(ln, dtype=np.float32) / sr
        kick = np.sin(2 * np.pi * (120 * np.exp(-lt * 26.0) + 42.0) * lt) * np.exp(-lt * 15.0)
        mix2[st:st + ln] += kick * 0.45
        if b % 2 == 1:
            ln_s = min(int(0.14 * sr), n2 - st)
            lt_s = np.arange(ln_s, dtype=np.float32) / sr
            sn = (rng.standard_normal(ln_s).astype(np.float32) * 0.7 + np.sin(2 * np.pi * 210 * lt_s) * 0.3) * np.exp(-lt_s * 22.0)
            mix2[st:st + ln_s] += sn * 0.28

    # Menacing brass alarm octave pulse
    siren = np.sin(2 * np.pi * (round(130.81 * dur2) / dur2) * t2) * 0.12 + np.sin(2 * np.pi * (round(138.59 * dur2) / dur2) * t2) * 0.08
    mix2 += siren * (0.5 + 0.5 * np.sin(2 * np.pi * 4.0 * t2 / dur2))
    mix2 /= max(1.0, np.max(np.abs(mix2))) * 1.12
    save_wav(SFX_DIR / "boss_music.wav", mix2, sr)


def main() -> None:
    build_biomes()
    build_trap_icons()
    build_music()


if __name__ == "__main__":
    main()
