#!/usr/bin/env python3
"""Procedural 16-bit 22050Hz mono WAV SFX generator using Python 3 stdlib only."""

import math
import random
import struct
import sys
import wave
from pathlib import Path

SAMPLE_RATE = 22050


def write_wav(path: Path, samples: list[float], peak: float = 0.88) -> None:
    if not samples:
        raise ValueError(f"Empty sample buffer for {path.name}")
    max_amp = max(abs(s) for s in samples) or 1.0
    scale = peak / max_amp
    pcm = bytearray()
    for s in samples:
        val = max(-32767, min(32767, int(s * scale * 32767.0)))
        pcm.extend(struct.pack("<h", val))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(pcm))


def make_samples(duration: float) -> tuple[int, list[float]]:
    n = max(1, int(SAMPLE_RATE * duration))
    return n, [0.0] * n


def gen_pistol(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.24)
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        env_snap = math.exp(-t * 48.0)
        env_tail = math.exp(-t * 16.0)
        thump = math.sin(2.0 * math.pi * (190.0 * math.exp(-t * 28.0) + 55.0) * t) * env_snap
        noise = rng.uniform(-1.0, 1.0)
        lp = 0.65 * lp + 0.35 * noise
        buf[i] = 0.75 * thump + 0.85 * lp * env_tail
    return buf


def gen_shotgun(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.46)
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        boom = math.sin(2.0 * math.pi * (120.0 * math.exp(-t * 14.0) + 42.0) * t) * math.exp(-t * 11.0)
        noise = rng.uniform(-1.0, 1.0)
        lp = 0.52 * lp + 0.48 * noise
        crack = lp * math.exp(-t * 8.5)
        buf[i] = 0.9 * boom + 0.95 * crack
    return buf


def gen_smg(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.14)
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        pop = math.sin(2.0 * math.pi * (260.0 * math.exp(-t * 45.0) + 90.0) * t) * math.exp(-t * 55.0)
        noise = rng.uniform(-1.0, 1.0)
        lp = 0.45 * lp + 0.55 * noise
        buf[i] = 0.65 * pop + 0.75 * lp * math.exp(-t * 32.0)
    return buf


def gen_rifle(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.38)
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        crack = math.sin(2.0 * math.pi * (340.0 * math.exp(-t * 32.0) + 75.0) * t) * math.exp(-t * 26.0)
        ring = math.sin(2.0 * math.pi * 1180.0 * t) * math.exp(-t * 22.0) * 0.16
        noise = rng.uniform(-1.0, 1.0)
        lp = 0.58 * lp + 0.42 * noise
        buf[i] = 0.8 * crack + ring + 0.9 * lp * math.exp(-t * 10.5)
    return buf


def gen_assault_rifle(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.21)
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        punch = math.sin(2.0 * math.pi * (230.0 * math.exp(-t * 38.0) + 70.0) * t) * math.exp(-t * 36.0)
        noise = rng.uniform(-1.0, 1.0)
        lp = 0.50 * lp + 0.50 * noise
        buf[i] = 0.72 * punch + 0.82 * lp * math.exp(-t * 20.0)
    return buf


def gen_rpg_fire(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.62)
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        thump = math.sin(2.0 * math.pi * (140.0 * math.exp(-t * 12.0) + 45.0) * t) * math.exp(-t * 14.0)
        noise = rng.uniform(-1.0, 1.0)
        lp = 0.72 * lp + 0.28 * noise
        whoosh_env = math.sin(min(1.0, t / 0.12) * math.pi * 0.5) * math.exp(-max(0.0, t - 0.10) * 4.5)
        whistle = math.sin(2.0 * math.pi * (320.0 + t * 240.0) * t) * whoosh_env * 0.18
        buf[i] = 0.75 * thump + 0.9 * lp * whoosh_env + whistle
    return buf


def gen_rpg_boom(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.95)
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        sub = math.sin(2.0 * math.pi * (82.0 * math.exp(-t * 5.0) + 28.0) * t) * math.exp(-t * 4.2)
        noise = rng.uniform(-1.0, 1.0)
        lp = 0.80 * lp + 0.20 * noise
        crackle = (noise if rng.random() < 0.2 else 0.0) * math.exp(-t * 7.0) * 0.35
        buf[i] = 0.95 * sub + 0.9 * lp * math.exp(-t * 3.8) + crackle
    return buf


def gen_reload(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.36)
    clicks = [(0.02, 920.0, 0.04), (0.19, 1340.0, 0.05)]
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for start, freq, width in clicks:
            dt = t - start
            if 0.0 <= dt < width:
                env = math.exp(-dt * 95.0)
                val += math.sin(2.0 * math.pi * freq * dt) * env
                val += rng.uniform(-0.35, 0.35) * math.exp(-dt * 140.0)
        buf[i] = val
    return buf


def gen_dry_fire(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.09)
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 130.0)
        buf[i] = (math.sin(2.0 * math.pi * 1750.0 * t) * 0.65 + rng.uniform(-0.4, 0.4)) * env
    return buf


def gen_melee(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.25)
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        noise = rng.uniform(-1.0, 1.0)
        lp = 0.78 * lp + 0.22 * noise
        whoosh = lp * math.sin(min(1.0, t / 0.14) * math.pi) * 0.55
        hit = 0.0
        if t >= 0.09:
            dt = t - 0.09
            hit = math.sin(2.0 * math.pi * (145.0 * math.exp(-dt * 24.0) + 52.0) * dt) * math.exp(-dt * 22.0)
        buf[i] = whoosh + hit * 0.9
    return buf


def gen_headshot(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.18)
    for i in range(n):
        t = i / SAMPLE_RATE
        crunch = rng.uniform(-1.0, 1.0) * math.exp(-t * 48.0) * 0.6
        ping = math.sin(2.0 * math.pi * 1480.0 * t) * math.exp(-t * 28.0) * 0.55
        overtone = math.sin(2.0 * math.pi * 2220.0 * t) * math.exp(-t * 34.0) * 0.3
        buf[i] = crunch + ping + overtone
    return buf


def gen_zombie_hit(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.14)
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        thud = math.sin(2.0 * math.pi * (135.0 * math.exp(-t * 30.0) + 48.0) * t) * math.exp(-t * 34.0)
        lp = 0.7 * lp + 0.3 * rng.uniform(-1.0, 1.0)
        buf[i] = 0.8 * thud + 0.45 * lp * math.exp(-t * 40.0)
    return buf


def gen_barricade_hit(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.20)
    for i in range(n):
        t = i / SAMPLE_RATE
        wood = math.sin(2.0 * math.pi * 165.0 * t) * math.exp(-t * 26.0)
        clang = math.sin(2.0 * math.pi * 490.0 * t) * math.exp(-t * 38.0) * 0.35
        noise = rng.uniform(-0.35, 0.35) * math.exp(-t * 45.0)
        buf[i] = wood + clang + noise
    return buf


def gen_barricade_shock(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.28)
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 14.0)
        mod = math.sin(2.0 * math.pi * 95.0 * t)
        zap = math.sin(2.0 * math.pi * (620.0 + 380.0 * mod) * t)
        crackle = rng.uniform(-0.6, 0.6) if rng.random() < 0.35 else 0.0
        buf[i] = (0.65 * zap + crackle) * env
    return buf


def gen_wave_horn(_: random.Random) -> list[float]:
    n, buf = make_samples(1.15)
    for i in range(n):
        t = i / SAMPLE_RATE
        attack = min(1.0, t / 0.18)
        release = min(1.0, max(0.0, (1.15 - t) / 0.35))
        env = attack * release
        f0 = 110.0 - 8.0 * (t / 1.15)
        horn = (
            0.60 * math.sin(2.0 * math.pi * f0 * t)
            + 0.32 * math.sin(2.0 * math.pi * (f0 * 2.0) * t)
            + 0.18 * math.sin(2.0 * math.pi * (f0 * 3.0) * t)
        )
        buf[i] = horn * env
    return buf


def gen_rain_loop(rng: random.Random) -> list[float]:
    n, buf = make_samples(2.4)
    lp = 0.0
    hp = 0.0
    prev = 0.0
    for i in range(n):
        white = rng.uniform(-1.0, 1.0)
        lp = 0.82 * lp + 0.18 * white
        hp = 0.92 * (hp + lp - prev)
        prev = lp
        drop = rng.uniform(-0.4, 0.4) if rng.random() < 0.004 else 0.0
        buf[i] = hp * 0.55 + lp * 0.25 + drop
    fade = int(0.08 * SAMPLE_RATE)
    for i in range(fade):
        w = i / fade
        buf[i] = buf[i] * w + buf[n - fade + i] * (1.0 - w)
    return buf


GENERATORS = {
    "pistol.wav": gen_pistol,
    "shotgun.wav": gen_shotgun,
    "smg.wav": gen_smg,
    "rifle.wav": gen_rifle,
    "assault_rifle.wav": gen_assault_rifle,
    "rpg_fire.wav": gen_rpg_fire,
    "rpg_boom.wav": gen_rpg_boom,
    "reload.wav": gen_reload,
    "dry_fire.wav": gen_dry_fire,
    "melee.wav": gen_melee,
    "headshot.wav": gen_headshot,
    "zombie_hit.wav": gen_zombie_hit,
    "barricade_hit.wav": gen_barricade_hit,
    "barricade_shock.wav": gen_barricade_shock,
    "wave_horn.wav": gen_wave_horn,
    "rain_loop.wav": gen_rain_loop,
}


def main() -> int:
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("assets/sfx")
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = random.Random(20261202)
    for filename, fn in GENERATORS.items():
        samples = fn(rng)
        write_wav(out_dir / filename, samples)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
