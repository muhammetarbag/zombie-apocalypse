#!/usr/bin/env python3
"""Procedural 16-bit 22050Hz mono WAV SFX generator using Python 3 stdlib only."""

import math
import random
import struct
import sys
import wave
from pathlib import Path

SAMPLE_RATE = 22050
DEFAULT_PEAK_DBFS = -9.2
RAIN_PEAK_DBFS = -20.0


def dbfs_to_amp(dbfs: float) -> float:
    return 10.0 ** (dbfs / 20.0)


def make_samples(duration: float) -> tuple[int, list[float]]:
    n = max(1, int(SAMPLE_RATE * duration))
    return n, [0.0] * n


def apply_biquad(
    samples: list[float],
    mode: str,
    cutoff_hz: float,
    q: float = 0.707,
) -> list[float]:
    """Apply a RBJ biquad filter ('lpf', 'hpf', or 'bpf') to a sample buffer."""
    fc = max(20.0, min(SAMPLE_RATE * 0.45, cutoff_hz))
    w0 = 2.0 * math.pi * fc / SAMPLE_RATE
    cos_w0 = math.cos(w0)
    sin_w0 = math.sin(w0)
    alpha = sin_w0 / (2.0 * max(0.1, q))

    if mode == "lpf":
        b0 = (1.0 - cos_w0) * 0.5
        b1 = 1.0 - cos_w0
        b2 = (1.0 - cos_w0) * 0.5
    elif mode == "hpf":
        b0 = (1.0 + cos_w0) * 0.5
        b1 = -(1.0 + cos_w0)
        b2 = (1.0 + cos_w0) * 0.5
    elif mode == "bpf":
        b0 = alpha
        b1 = 0.0
        b2 = -alpha
    else:
        raise ValueError(f"Unsupported biquad mode: {mode}")

    a0 = 1.0 + alpha
    a1 = -2.0 * cos_w0
    a2 = 1.0 - alpha

    b0 /= a0
    b1 /= a0
    b2 /= a0
    a1 /= a0
    a2 /= a0

    out = [0.0] * len(samples)
    x1 = x2 = y1 = y2 = 0.0
    for i, x0 in enumerate(samples):
        y0 = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        out[i] = y0
        x2, x1 = x1, x0
        y2, y1 = y1, y0
    return out


def dc_block(samples: list[float], r: float = 0.995) -> list[float]:
    out = [0.0] * len(samples)
    x_prev = 0.0
    y_prev = 0.0
    for i, x in enumerate(samples):
        y = x - x_prev + r * y_prev
        out[i] = y
        x_prev = x
        y_prev = y
    return out


def apply_edge_fade(samples: list[float], fade_in_ms: float = 2.0, fade_out_ms: float = 6.0) -> list[float]:
    n = len(samples)
    fi = min(n // 2, max(1, int(SAMPLE_RATE * fade_in_ms * 0.001)))
    fo = min(n // 2, max(1, int(SAMPLE_RATE * fade_out_ms * 0.001)))
    out = list(samples)
    for i in range(fi):
        out[i] *= i / fi
    for i in range(fo):
        out[n - 1 - i] *= i / fo
    return out


def soft_saturate_and_normalize(samples: list[float], peak_dbfs: float, drive: float = 1.5) -> list[float]:
    max_raw = max((abs(s) for s in samples), default=0.0)
    if max_raw <= 1e-9:
        return [0.0] * len(samples)
    inv_raw = 1.0 / max_raw
    norm_tanh = 1.0 / math.tanh(drive)
    shaped = [math.tanh(s * inv_raw * drive) * norm_tanh for s in samples]
    max_shaped = max(abs(s) for s in shaped) or 1.0
    target_amp = dbfs_to_amp(peak_dbfs)
    scale = target_amp / max_shaped
    return [s * scale for s in shaped]


def write_wav(path: Path, samples: list[float], peak_dbfs: float = DEFAULT_PEAK_DBFS, is_loop: bool = False) -> None:
    if not samples:
        raise ValueError(f"Empty sample buffer for {path.name}")
    cleaned = dc_block(samples)
    if not is_loop:
        cleaned = apply_edge_fade(cleaned)
    final = soft_saturate_and_normalize(cleaned, peak_dbfs=peak_dbfs)
    pcm = bytearray()
    for s in final:
        val = max(-32767, min(32767, int(round(s * 32767.0))))
        pcm.extend(struct.pack("<h", val))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(pcm))


class PinkNoise:
    """Paul Kellet's 7-stage IIR pink noise generator."""

    def __init__(self, rng: random.Random) -> None:
        self.rng = rng
        self.b0 = self.b1 = self.b2 = self.b3 = self.b4 = self.b5 = self.b6 = 0.0

    def next(self) -> float:
        white = self.rng.uniform(-1.0, 1.0)
        self.b0 = 0.99886 * self.b0 + white * 0.0555179
        self.b1 = 0.99332 * self.b1 + white * 0.0750759
        self.b2 = 0.96900 * self.b2 + white * 0.1538520
        self.b3 = 0.86650 * self.b3 + white * 0.3104856
        self.b4 = 0.55000 * self.b4 + white * 0.5329522
        self.b5 = -0.7616 * self.b5 - white * 0.0168980
        pink = (self.b0 + self.b1 + self.b2 + self.b3 + self.b4 + self.b5 + self.b6 + white * 0.5362) * 0.11
        self.b6 = white * 0.115926
        return pink


def pitch_drop_sine(n: int, f_start: float, f_end: float, drop_rate: float, decay_rate: float) -> list[float]:
    buf = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = f_end + (f_start - f_end) * math.exp(-t * drop_rate)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        atk = min(1.0, t / 0.0015)
        buf[i] = math.sin(phase) * math.exp(-t * decay_rate) * atk
    return buf


def gen_pistol(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.26)
    pink = PinkNoise(rng)
    body = pitch_drop_sine(n, 225.0, 56.0, 36.0, 36.0)
    raw_snap = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 48.0) for i in range(n)]
    raw_tail = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 15.0) for i in range(n)]
    snap = apply_biquad(raw_snap, "lpf", 2300.0, q=0.8)
    tail = apply_biquad(raw_tail, "lpf", 920.0, q=0.7)
    return [0.85 * body[i] + 0.90 * snap[i] + 0.45 * tail[i] for i in range(n)]


def gen_shotgun(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.52)
    pink = PinkNoise(rng)
    sub = pitch_drop_sine(n, 145.0, 38.0, 16.0, 11.5)
    raw_blast = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 10.5) for i in range(n)]
    raw_boom = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 6.2) for i in range(n)]
    blast = apply_biquad(raw_blast, "lpf", 1450.0, q=0.75)
    boom = apply_biquad(raw_boom, "lpf", 440.0, q=0.7)
    return [0.95 * sub[i] + 0.80 * blast[i] + 0.65 * boom[i] for i in range(n)]


def gen_smg(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.15)
    pink = PinkNoise(rng)
    pop = pitch_drop_sine(n, 255.0, 82.0, 52.0, 52.0)
    raw_crack = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 38.0) for i in range(n)]
    crack = apply_biquad(raw_crack, "lpf", 2100.0, q=0.85)
    return [0.80 * pop[i] + 0.85 * crack[i] for i in range(n)]


def gen_rifle(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.44)
    pink = PinkNoise(rng)
    body = pitch_drop_sine(n, 210.0, 52.0, 26.0, 20.0)
    raw_crack = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 28.0) for i in range(n)]
    raw_tail = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 8.5) for i in range(n)]
    crack = apply_biquad(raw_crack, "lpf", 2800.0, q=0.8)
    tail = apply_biquad(raw_tail, "lpf", 1050.0, q=0.7)

    buf = [0.85 * body[i] + 0.90 * crack[i] + 0.50 * tail[i] for i in range(n)]
    # Subtle outdoor/room slapback echo
    d1 = int(0.055 * SAMPLE_RATE)
    d2 = int(0.115 * SAMPLE_RATE)
    for i in range(n - 1, -1, -1):
        if i >= d1:
            buf[i] += tail[i - d1] * 0.24
        if i >= d2:
            buf[i] += tail[i - d2] * 0.12
    return buf


def gen_assault_rifle(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.22)
    pink = PinkNoise(rng)
    punch = pitch_drop_sine(n, 235.0, 66.0, 38.0, 34.0)
    raw_crack = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 24.0) for i in range(n)]
    raw_tail = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 14.0) for i in range(n)]
    crack = apply_biquad(raw_crack, "lpf", 2500.0, q=0.8)
    tail = apply_biquad(raw_tail, "lpf", 950.0, q=0.7)
    return [0.80 * punch[i] + 0.85 * crack[i] + 0.40 * tail[i] for i in range(n)]


def gen_rpg_fire(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.65)
    pink = PinkNoise(rng)
    thump = pitch_drop_sine(n, 125.0, 42.0, 14.0, 14.0)
    raw_whoosh = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.sin(min(1.0, t / 0.10) * math.pi * 0.5) * math.exp(-max(0.0, t - 0.08) * 4.8)
        raw_whoosh[i] = pink.next() * env
    whoosh_low = apply_biquad(raw_whoosh, "lpf", 850.0, q=0.75)
    whoosh_mid = apply_biquad(raw_whoosh, "bpf", 520.0, q=1.1)
    return [0.75 * thump[i] + 0.85 * whoosh_low[i] + 0.45 * whoosh_mid[i] for i in range(n)]


def gen_rpg_boom(rng: random.Random) -> list[float]:
    n, _ = make_samples(1.05)
    pink = PinkNoise(rng)
    sub = pitch_drop_sine(n, 92.0, 34.0, 6.5, 3.8)
    # Warm 60Hz chest-shake core
    core_60 = [math.sin(2.0 * math.pi * 60.0 * (i / SAMPLE_RATE)) * math.exp(-(i / SAMPLE_RATE) * 4.4) * min(1.0, (i / SAMPLE_RATE) / 0.008) for i in range(n)]
    raw_rumble = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 3.4) for i in range(n)]
    raw_debris = [(pink.next() if rng.random() < 0.25 else 0.0) * math.exp(-(i / SAMPLE_RATE) * 6.0) for i in range(n)]
    rumble = apply_biquad(raw_rumble, "lpf", 480.0, q=0.7)
    debris = apply_biquad(raw_debris, "lpf", 950.0, q=0.8)
    return [0.75 * sub[i] + 0.65 * core_60[i] + 0.90 * rumble[i] + 0.45 * debris[i] for i in range(n)]


def gen_reload(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.40)
    pink = PinkNoise(rng)
    raw_noise = [0.0] * n
    events = [
        (0.025, 0.045, 920.0, 1480.0, 110.0),
        (0.210, 0.055, 1180.0, 1890.0, 95.0),
    ]
    for i in range(n):
        t = i / SAMPLE_RATE
        for start, dur, f1, f2, decay in events:
            dt = t - start
            if 0.0 <= dt < dur:
                env = math.exp(-dt * decay) * min(1.0, dt / 0.001)
                metal = (
                    0.55 * math.sin(2.0 * math.pi * f1 * dt)
                    + 0.35 * math.sin(2.0 * math.pi * f2 * dt)
                ) * env
                buf[i] += metal
                raw_noise[i] += pink.next() * math.exp(-dt * 140.0)
    filt_noise = apply_biquad(raw_noise, "bpf", 1750.0, q=1.2)
    return [buf[i] + 0.85 * filt_noise[i] for i in range(n)]


def gen_dry_fire(rng: random.Random) -> list[float]:
    n, buf = make_samples(0.10)
    pink = PinkNoise(rng)
    raw_noise = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 145.0) * min(1.0, t / 0.0008)
        buf[i] = (
            0.55 * math.sin(2.0 * math.pi * 1380.0 * t)
            + 0.35 * math.sin(2.0 * math.pi * 2150.0 * t)
        ) * env
        raw_noise[i] = pink.next() * math.exp(-t * 165.0)
    click_noise = apply_biquad(raw_noise, "bpf", 1900.0, q=1.4)
    return [buf[i] + 0.90 * click_noise[i] for i in range(n)]


def gen_melee(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.26)
    pink = PinkNoise(rng)
    raw_whoosh = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        if t < 0.14:
            raw_whoosh[i] = pink.next() * math.sin((t / 0.14) * math.pi)
    whoosh = apply_biquad(raw_whoosh, "bpf", 460.0, q=1.0)

    hit_start = int(0.085 * SAMPLE_RATE)
    hit_body = [0.0] * n
    hit_noise_raw = [0.0] * n
    phase = 0.0
    for i in range(hit_start, n):
        dt = (i - hit_start) / SAMPLE_RATE
        freq = 50.0 + 115.0 * math.exp(-dt * 26.0)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = math.exp(-dt * 24.0) * min(1.0, dt / 0.0015)
        ring = math.sin(2.0 * math.pi * 360.0 * dt) * math.exp(-dt * 42.0) * 0.25
        hit_body[i] = math.sin(phase) * env + ring
        hit_noise_raw[i] = pink.next() * math.exp(-dt * 48.0)
    hit_noise = apply_biquad(hit_noise_raw, "lpf", 1150.0, q=0.8)
    return [0.45 * whoosh[i] + 0.95 * hit_body[i] + 0.65 * hit_noise[i] for i in range(n)]


def gen_headshot(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.20)
    pink = PinkNoise(rng)
    flesh_thud = pitch_drop_sine(n, 155.0, 48.0, 32.0, 34.0)
    raw_crack = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        # Double micro-transient for crisp bone crack
        c1 = math.exp(-t * 85.0)
        c2 = math.exp(-max(0.0, t - 0.012) * 95.0) if t >= 0.012 else 0.0
        raw_crack[i] = pink.next() * (c1 + 0.75 * c2)
    bone_crack = apply_biquad(raw_crack, "bpf", 2100.0, q=1.1)
    flesh_splat = apply_biquad(
        [pink.next() * math.exp(-(i / SAMPLE_RATE) * 42.0) for i in range(n)],
        "lpf",
        900.0,
        q=0.7,
    )
    return [0.85 * flesh_thud[i] + 0.95 * bone_crack[i] + 0.50 * flesh_splat[i] for i in range(n)]


def gen_zombie_hit(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.15)
    pink = PinkNoise(rng)
    thud = pitch_drop_sine(n, 135.0, 46.0, 34.0, 36.0)
    raw_flesh = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 44.0) for i in range(n)]
    flesh = apply_biquad(raw_flesh, "lpf", 880.0, q=0.75)
    return [0.85 * thud[i] + 0.65 * flesh[i] for i in range(n)]


def gen_barricade_hit(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.22)
    pink = PinkNoise(rng)
    wood = pitch_drop_sine(n, 145.0, 62.0, 22.0, 24.0)
    metal = [
        math.sin(2.0 * math.pi * 385.0 * (i / SAMPLE_RATE)) * math.exp(-(i / SAMPLE_RATE) * 36.0) * 0.28
        for i in range(n)
    ]
    raw_impact = [pink.next() * math.exp(-(i / SAMPLE_RATE) * 40.0) for i in range(n)]
    impact = apply_biquad(raw_impact, "lpf", 760.0, q=0.8)
    return [0.90 * wood[i] + metal[i] + 0.65 * impact[i] for i in range(n)]


def gen_barricade_shock(rng: random.Random) -> list[float]:
    n, _ = make_samples(0.30)
    pink = PinkNoise(rng)
    raw_arc = [0.0] * n
    hum = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 13.0) * min(1.0, t / 0.003)
        hum[i] = (
            0.55 * math.sin(2.0 * math.pi * 120.0 * t)
            + 0.30 * math.sin(2.0 * math.pi * 240.0 * t)
        ) * env
        burst = 1.0 if (math.sin(2.0 * math.pi * 42.0 * t) > -0.2 and rng.random() < 0.65) else 0.15
        raw_arc[i] = pink.next() * burst * env
    arc_bpf = apply_biquad(raw_arc, "bpf", 1750.0, q=1.1)
    arc_lpf = apply_biquad(raw_arc, "lpf", 2400.0, q=0.7)
    return [0.45 * hum[i] + 0.75 * arc_bpf[i] + 0.40 * arc_lpf[i] for i in range(n)]


def gen_wave_horn(rng: random.Random) -> list[float]:
    n, _ = make_samples(1.25)
    pink = PinkNoise(rng)
    raw_horn = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        attack = min(1.0, t / 0.24)
        release = min(1.0, max(0.0, (1.25 - t) / 0.40))
        env = math.sin(attack * math.pi * 0.5) * math.sin(release * math.pi * 0.5)
        f0 = 98.0 - 6.0 * (t / 1.25)
        phase += 2.0 * math.pi * f0 / SAMPLE_RATE
        horn = (
            0.65 * math.sin(phase)
            + 0.30 * math.sin(2.0 * phase)
            + 0.12 * math.sin(3.0 * phase)
            + 0.08 * pink.next()
        )
        raw_horn[i] = horn * env
    return apply_biquad(raw_horn, "lpf", 620.0, q=0.7)


def gen_rain_loop(rng: random.Random) -> list[float]:
    duration = 3.0
    fade_sec = 0.25
    fade = int(fade_sec * SAMPLE_RATE)
    n_out = int(duration * SAMPLE_RATE)
    n_total = n_out + fade

    pink = PinkNoise(rng)
    raw = [0.0] * n_total
    for i in range(n_total):
        t = i / SAMPLE_RATE
        # Subtle slow atmospheric swell so the rain feels alive
        swell = 0.92 + 0.08 * math.sin(2.0 * math.pi * t / duration)
        raw[i] = pink.next() * swell

    warm = apply_biquad(raw, "lpf", 2200.0, q=0.65)
    clean = apply_biquad(warm, "hpf", 120.0, q=0.7)

    buf = clean[:n_out]
    for i in range(fade):
        theta = (i / fade) * (math.pi * 0.5)
        w_in = math.sin(theta)
        w_out = math.cos(theta)
        buf[i] = buf[i] * w_in + clean[n_out + i] * w_out
    return buf


GENERATORS = {
    "pistol.wav": (gen_pistol, DEFAULT_PEAK_DBFS, False),
    "shotgun.wav": (gen_shotgun, DEFAULT_PEAK_DBFS, False),
    "smg.wav": (gen_smg, DEFAULT_PEAK_DBFS, False),
    "rifle.wav": (gen_rifle, DEFAULT_PEAK_DBFS, False),
    "assault_rifle.wav": (gen_assault_rifle, DEFAULT_PEAK_DBFS, False),
    "rpg_fire.wav": (gen_rpg_fire, DEFAULT_PEAK_DBFS, False),
    "rpg_boom.wav": (gen_rpg_boom, DEFAULT_PEAK_DBFS, False),
    "reload.wav": (gen_reload, DEFAULT_PEAK_DBFS, False),
    "dry_fire.wav": (gen_dry_fire, DEFAULT_PEAK_DBFS, False),
    "melee.wav": (gen_melee, DEFAULT_PEAK_DBFS, False),
    "headshot.wav": (gen_headshot, DEFAULT_PEAK_DBFS, False),
    "zombie_hit.wav": (gen_zombie_hit, DEFAULT_PEAK_DBFS, False),
    "barricade_hit.wav": (gen_barricade_hit, DEFAULT_PEAK_DBFS, False),
    "barricade_shock.wav": (gen_barricade_shock, DEFAULT_PEAK_DBFS, False),
    "wave_horn.wav": (gen_wave_horn, DEFAULT_PEAK_DBFS, False),
    "rain_loop.wav": (gen_rain_loop, RAIN_PEAK_DBFS, True),
}


def main() -> int:
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("assets/sfx")
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = random.Random(20261202)
    for filename, (fn, peak_dbfs, is_loop) in GENERATORS.items():
        samples = fn(rng)
        write_wav(out_dir / filename, samples, peak_dbfs=peak_dbfs, is_loop=is_loop)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
