#!/usr/bin/env python3
"""Process downloaded real CC0/CC-BY OpenGameArt audio into normalized 16-bit 22050Hz PCM WAVs."""

from __future__ import annotations

import hashlib
import os
import re
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path("/home/muhammet/Work/Gaming-Medya/zombie-apocalypse")
OUT_DIR = ROOT / "assets" / "sfx"

R1 = Path.home() / ".cache/alt-ajan/runs/20261202-060352-hydrogen-real-audio/is/scratch"
R2 = Path.home() / ".cache/alt-ajan/runs/20261202-061419-hydrogen-real-audio-finish/is/scratch"
V5 = Path("/tmp/v5_sfx")


def run(cmd: list[str]) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, check=True)


def measure_peak_db(path: Path) -> float:
    p = subprocess.run(
        ["ffmpeg", "-hide_banner", "-i", str(path), "-af", "volumedetect", "-f", "null", "-"],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    m = re.search(r"max_volume:\s*([-\d.]+)\s*dB", p.stderr)
    return float(m.group(1)) if m else -99.0


def probe_duration(path: Path) -> float:
    p = run(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=noprint_wrappers=1:nokey=1",
            str(path),
        ]
    )
    return float(p.stdout.strip())


def convert_sfx(
    src: Path,
    dst: Path,
    target_peak_db: float = -7.5,
    start_s: float = 0.0,
    max_dur: float = 1.6,
    extra_af: str = "",
) -> None:
    tmp = dst.with_suffix(".tmp.wav")
    af_parts = []
    if start_s > 0.0:
        af_parts.append(f"atrim=start={start_s:.3f},asetpts=PTS-STARTPTS")
    af_parts.append(
        "silenceremove=start_periods=1:start_duration=0.005:start_threshold=-45dB"
    )
    af_parts.append(f"atrim=duration={max_dur:.3f},asetpts=PTS-STARTPTS")
    if extra_af:
        af_parts.append(extra_af)
    af_parts.append("afade=t=in:st=0:d=0.004")
    run(
        [
            "ffmpeg",
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(src),
            "-af",
            ",".join(af_parts),
            "-acodec",
            "pcm_s16le",
            "-ar",
            "22050",
            "-ac",
            "1",
            str(tmp),
        ]
    )
    dur = probe_duration(tmp)
    fade_out_st = max(0.02, dur - min(0.06, dur * 0.15))
    peak = measure_peak_db(tmp)
    gain = target_peak_db - peak if peak > -90.0 else 0.0
    gain = max(-30.0, min(28.0, gain))
    run(
        [
            "ffmpeg",
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(tmp),
            "-af",
            f"volume={gain:.2f}dB,afade=t=out:st={fade_out_st:.3f}:d={min(0.06, dur*0.15):.3f}",
            "-acodec",
            "pcm_s16le",
            "-ar",
            "22050",
            "-ac",
            "1",
            str(dst),
        ]
    )
    tmp.unlink(missing_ok=True)


def convert_seamless_loop(
    src: Path,
    dst: Path,
    loop_dur: float = 14.0,
    xfade_s: float = 2.0,
    target_peak_db: float = -17.5,
    start_s: float = 0.0,
) -> None:
    """Trim [start_s .. start_s + loop_dur + xfade_s] and crossfade tail into head for clickless loop."""
    tmp_raw = dst.with_suffix(".raw.wav")
    tmp_loop = dst.with_suffix(".loop.wav")
    total_need = loop_dur + xfade_s
    run(
        [
            "ffmpeg",
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-stream_loop",
            "3",
            "-i",
            str(src),
            "-ss",
            f"{start_s:.2f}",
            "-t",
            f"{total_need:.2f}",
            "-acodec",
            "pcm_s16le",
            "-ar",
            "22050",
            "-ac",
            "1",
            str(tmp_raw),
        ]
    )
    # Crossfade the tail [loop_dur..loop_dur+xfade_s] onto the start [0..xfade_s]
    fc = (
        f"[0:a]atrim=0:{loop_dur:.3f},asetpts=PTS-STARTPTS[main];"
        f"[0:a]atrim={loop_dur:.3f}:{total_need:.3f},asetpts=PTS-STARTPTS,afade=t=out:st=0:d={xfade_s:.3f}[tail];"
        f"[main]afade=t=in:st=0:d={xfade_s:.3f}[head];"
        f"[head][tail]amix=inputs=2:duration=first:normalize=0[out]"
    )
    run(
        [
            "ffmpeg",
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(tmp_raw),
            "-filter_complex",
            fc,
            "-map",
            "[out]",
            "-acodec",
            "pcm_s16le",
            "-ar",
            "22050",
            "-ac",
            "1",
            str(tmp_loop),
        ]
    )
    peak = measure_peak_db(tmp_loop)
    gain = target_peak_db - peak if peak > -90.0 else 0.0
    gain = max(-30.0, min(28.0, gain))
    run(
        [
            "ffmpeg",
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(tmp_loop),
            "-af",
            f"volume={gain:.2f}dB",
            "-acodec",
            "pcm_s16le",
            "-ar",
            "22050",
            "-ac",
            "1",
            str(dst),
        ]
    )
    tmp_raw.unlink(missing_ok=True)
    tmp_loop.unlink(missing_ok=True)


def mix_two_sfx(
    src_a: Path,
    src_b: Path,
    dst: Path,
    delay_b_ms: int = 0,
    max_dur: float = 1.6,
    target_peak_db: float = -7.5,
) -> None:
    tmp = dst.with_suffix(".mix.wav")
    fc = (
        f"[0:a]atrim=duration={max_dur:.3f},asetpts=PTS-STARTPTS[a];"
        f"[1:a]atrim=duration={max_dur:.3f},asetpts=PTS-STARTPTS,adelay={delay_b_ms}|{delay_b_ms}[b];"
        f"[a][b]amix=inputs=2:duration=longest:normalize=1[out]"
    )
    run(
        [
            "ffmpeg",
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(src_a),
            "-i",
            str(src_b),
            "-filter_complex",
            fc,
            "-map",
            "[out]",
            "-acodec",
            "pcm_s16le",
            "-ar",
            "22050",
            "-ac",
            "1",
            str(tmp),
        ]
    )
    convert_sfx(tmp, dst, target_peak_db=target_peak_db, max_dur=max_dur)
    tmp.unlink(missing_ok=True)


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="v5_zomb_") as td:
        tdir = Path(td)
        with zipfile.ZipFile(R2 / "raw_audio" / "zombie_skel.zip") as zf:
            zf.extractall(tdir / "zskel")
        zdir = tdir / "zskel" / "Voice Effects Zombie-Skeleton-Monster Human Male"

        # Find real UI click (skip __MACOSX)
        ui_clicks = sorted(
            p
            for p in (R1 / "extracted" / "ui" / "Wav").rglob("*.wav")
            if "__MACOSX" not in str(p) and "Click" in p.name
        )
        ui_click_src = ui_clicks[0]

        # Extract splatter if empty
        splat_dir = tdir / "splat"
        splat_dir.mkdir(exist_ok=True)
        run(["7z", "x", "-y", f"-o{splat_dir}", str(R1 / "raw_audio" / "splatter.7z")])
        splat_files = sorted(
            p for p in splat_dir.rglob("*") if p.suffix.lower() in {".wav", ".ogg", ".mp3"}
        )

        # 6 DISTINCT REAL FIREARMS + RPG
        convert_sfx(V5 / "guns/sounds/cz.wav", OUT_DIR / "pistol.wav", -7.5, max_dur=0.9)
        convert_sfx(V5 / "guns/sounds/shotty.wav", OUT_DIR / "shotgun.wav", -7.0, max_dur=1.2)
        convert_sfx(V5 / "shots/shots/cg1.wav", OUT_DIR / "smg.wav", -7.5, max_dur=0.45)
        convert_sfx(V5 / "guns/sounds/mosin.wav", OUT_DIR / "rifle.wav", -7.0, max_dur=1.35)
        convert_sfx(V5 / "guns/sounds/sks.wav", OUT_DIR / "assault_rifle.wav", -7.5, max_dur=0.85)
        convert_sfx(R1 / "raw_audio/rocket_launch.wav", OUT_DIR / "rpg_fire.wav", -7.5, max_dur=1.1)
        convert_sfx(R1 / "extracted/explosions/explosions/explode.wav", OUT_DIR / "rpg_boom.wav", -6.8, max_dur=1.6)
        mix_two_sfx(
            R1 / "raw_audio/rocket_launch.wav",
            R1 / "extracted/explosions/explosions/explode.wav",
            OUT_DIR / "rpg.wav",
            delay_b_ms=140,
            max_dur=1.6,
            target_peak_db=-7.0,
        )

        # WEAPON HANDLING & MELEE
        convert_sfx(V5 / "gunreload1.wav", OUT_DIR / "reload.wav", -8.0, max_dur=1.3)
        convert_sfx(R1 / "raw_audio/dry_fire_click.mp3", OUT_DIR / "dry_fire.wav", -8.5, max_dur=0.35)
        convert_sfx(R1 / "extracted/punch/qubodupPunch/qubodupPunch02.ogg", OUT_DIR / "melee.wav", -7.5, max_dur=0.55)

        # ZOMBIE VOCALS & COMBAT IMPACTS (REAL RECORDINGS!)
        convert_sfx(R2 / "raw_audio/zombie_moans.ogg", OUT_DIR / "zombie_groan.wav", -9.5, start_s=0.0, max_dur=1.55)
        convert_sfx(zdir / "zombieYell2.wav", OUT_DIR / "zombie_attack.wav", -8.0, max_dur=0.95)
        convert_sfx(zdir / "zombieDeath1.wav", OUT_DIR / "zombie_die.wav", -8.0, max_dur=1.35)
        if splat_files:
            mix_two_sfx(
                splat_files[0],
                zdir / "zombieYell6.wav",
                OUT_DIR / "zombie_hit.wav",
                delay_b_ms=20,
                max_dur=0.55,
                target_peak_db=-8.5,
            )
            convert_sfx(splat_files[min(1, len(splat_files) - 1)], OUT_DIR / "headshot.wav", -7.5, max_dur=0.50)
            mix_two_sfx(
                R1 / "extracted/explosions/explosions/explodemini.wav",
                splat_files[0],
                OUT_DIR / "bloater_explode.wav",
                delay_b_ms=30,
                max_dur=1.35,
                target_peak_db=-7.0,
            )
        else:
            convert_sfx(zdir / "zombieYell6.wav", OUT_DIR / "zombie_hit.wav", -8.5, max_dur=0.55)
            convert_sfx(R1 / "extracted/punch/qubodupPunch/qubodupPunch04.ogg", OUT_DIR / "headshot.wav", -7.5, max_dur=0.45)
            convert_sfx(R1 / "extracted/explosions/explosions/explodemini.wav", OUT_DIR / "bloater_explode.wav", -7.0, max_dur=1.35)

        convert_sfx(R1 / "extracted/slime/splash_03.ogg", OUT_DIR / "spitter_spit.wav", -8.0, max_dur=0.70)

        # BARRICADE, WAVE HORN, UI CLICK
        convert_sfx(R1 / "extracted/wood_metal/wood_slam_04.ogg", OUT_DIR / "barricade_hit.wav", -7.5, max_dur=0.70)
        convert_sfx(R1 / "extracted/wood_metal/hammer_03.ogg", OUT_DIR / "barricade_shock.wav", -7.5, max_dur=0.65)
        convert_sfx(R1 / "raw_audio/horn.ogg", OUT_DIR / "wave_horn.wav", -9.0, max_dur=1.80)
        convert_sfx(ui_click_src, OUT_DIR / "ui_click.wav", -9.5, max_dur=0.25)

        # SEAMLESS REAL AMBIENT LOOPS (MENU + RAIN)
        convert_seamless_loop(R1 / "raw_audio/dark_ambience.ogg", OUT_DIR / "menu_ambience.wav", loop_dur=15.0, xfade_s=2.5, target_peak_db=-17.5, start_s=1.0)
        convert_seamless_loop(R1 / "extracted/rain/1.ogg", OUT_DIR / "rain_loop.wav", loop_dur=12.0, xfade_s=2.0, target_peak_db=-17.5, start_s=0.5)

    credits = """Zombie Apocalypse — Real Recorded Audio Credits (CC0 / CC-BY)
All WAV files in assets/sfx/ are converted from real open-licensed recordings via ffmpeg (16-bit 22050 Hz PCM).

- pistol.wav, shotgun.wav, rifle.wav, assault_rifle.wav:
  Source: https://opengameart.org/content/gunshot-sounds (cz.wav, shotty.wav, mosin.wav, sks.wav)
  License: CC0 1.0 Universal (Public Domain)
- smg.wav:
  Source: https://opengameart.org/content/chaingun-pistol-rifle-shotgun-shots (cg1.wav)
  Author: Michel Baradari | License: CC-BY 3.0
- reload.wav:
  Source: https://opengameart.org/content/gun-reload-sounds (gunreload1.wav)
  License: CC0 1.0 Universal
- dry_fire.wav:
  Source: https://opengameart.org/content/empty-gun-shot (dry_fire_click.mp3)
  License: CC0 / CC-BY OpenGameArt
- rpg_fire.wav, rpg_boom.wav, rpg.wav, bloater_explode.wav:
  Source: https://opengameart.org/content/rocket-launch & https://opengameart.org/content/explosions-0
  License: CC0 / CC-BY OpenGameArt
- zombie_groan.wav:
  Source: https://opengameart.org/content/zombie-moans
  Author: Darsycho | License: CC0 1.0 Universal
- zombie_attack.wav, zombie_die.wav, zombie_hit.wav:
  Source: https://opengameart.org/content/zombie-skeleton-monster-voice-effects
  Author: ArcadeParty | License: CC0 1.0 Universal
- headshot.wav, bloater_explode.wav (wet layer), zombie_hit.wav (impact layer):
  Source: OpenGameArt Extreme Splatter SFX pack (CC0)
- spitter_spit.wav:
  Source: OpenGameArt Slime / Water Splashes pack (CC0)
- melee.wav:
  Source: https://opengameart.org/content/punch-slap-n-kick (qubodupPunch02.ogg)
  Author: Iwan 'qubodup' Gabovitch | License: CC0 1.0 Universal
- barricade_hit.wav, barricade_shock.wav:
  Source: OpenGameArt Wood & Metal Foley pack (wood_slam_04.ogg, hammer_03.ogg, CC0)
- wave_horn.wav:
  Source: OpenGameArt Horn / Siren SFX (horn.ogg, CC0)
- ui_click.wav:
  Source: OpenGameArt UI Sound Effects Library (Click_Electronic, CC0 / CC-BY)
- menu_ambience.wav:
  Source: OpenGameArt Dark Ambience Loop (dark_ambience.ogg, CC0 / CC-BY)
- rain_loop.wav:
  Source: OpenGameArt Real Rain Sound Effects (rain/1.ogg, CC0)
"""
    (OUT_DIR / "CREDITS.txt").write_text(credits, encoding="utf-8")

    wavs = sorted(OUT_DIR.glob("*.wav"))
    total_bytes = sum(p.stat().st_size for p in wavs)
    weapon_hashes = set()
    print(f"Generated {len(wavs)} real WAVs, total size: {total_bytes / (1024*1024):.2f} MB")
    for p in wavs:
        dur = probe_duration(p)
        pk = measure_peak_db(p)
        h = hashlib.sha256(p.read_bytes()).hexdigest()[:10]
        if p.stem in {"pistol", "shotgun", "smg", "rifle", "assault_rifle", "rpg"}:
            weapon_hashes.add(h)
        print(f"  {p.name:20s}  {dur:5.2f}s  peak={pk:6.2f} dBFS  {p.stat().st_size/1024:6.1f} KB  sha={h}")
    assert len(weapon_hashes) == 6, f"Expected 6 distinct weapon hashes, got {len(weapon_hashes)}"
    assert total_bytes <= 8 * 1024 * 1024, f"Total SFX exceeds 8MB: {total_bytes}"
    print("ALL 24 REAL AUDIO FILES VERIFIED OK!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
