#!/usr/bin/env python3
"""Render the three workshop cassettes and automation machinery cues with lostwave."""

from pathlib import Path

import lostwave as lw
import numpy as np

RATE = 48000
OUT_DIR = Path(__file__).resolve().parent.parent


def _to_mono(signal: np.ndarray) -> np.ndarray:
    arr = np.asarray(signal, dtype=np.float64)
    return arr.mean(axis=1) if arr.ndim == 2 else arr


def _seamless_tape_loop(mix_signal: np.ndarray, seed: int, wow: float, flutter: float,
                        hiss: float, dropouts: float, age: float) -> np.ndarray:
    """Apply worn-cassette tape processing while keeping the loop boundary click-free."""
    mono = _to_mono(mix_signal)
    n = len(mono)
    xfade = int(0.06 * RATE)
    # Pad with wrapped head so tape filter/drift transitions smoothly across the seam
    extended = np.concatenate([mono, mono[:xfade]])
    processed = lw.fx.tape(
        extended,
        wow=wow,
        flutter=flutter,
        hiss=hiss,
        dropouts=dropouts,
        age=age,
        seed=seed,
    )
    loop = processed[:n].copy()
    tail = processed[n : n + xfade]
    phase = np.linspace(0.0, np.pi * 0.5, xfade)
    loop[:xfade] = loop[:xfade] * np.sin(phase) + tail * np.cos(phase)
    return loop


def _save_mono(name: str, signal: np.ndarray, target_lufs: float, fade_in: float = 0.0015,
               fade_out: float = 0.02, is_loop: bool = False) -> None:
    mono = _to_mono(signal)
    mono = lw.loudness.normalize(mono, target=target_lufs, ceil_db=-1.0, loop=is_loop)
    if not is_loop:
        mono = lw.fade(mono, fade_in, fade_out)
    path = OUT_DIR / f"{name}.wav"
    lw.write_wav(path, mono, bits=16, sr=RATE)
    lufs = lw.loudness.lufs(mono)
    tp = lw.loudness.true_peak_db(mono)
    print(f"WROTE {path}  {len(mono) / RATE:.2f}s  LUFS={lufs:+.1f}  TP={tp:+.1f} dBTP")


def render_cassettes() -> None:
    # Cassette 01: warm atmospheric lofi ambient tape
    song1 = lw.compose("dark_ambient", seed=101, bars=8, bpm=76, key="D", scale="dorian")
    mix1, _ = song1.render(loop=True)
    tape1 = _seamless_tape_loop(mix1, seed=201, wow=0.28, flutter=0.20, hiss=0.16, dropouts=0.06, age=0.35)
    _save_mono("cassette_01", tape1, target_lufs=-18.5, is_loop=True)

    # Cassette 02: moody late-night felt piano lounge tape
    song2 = lw.compose("piano_lament", seed=108, bars=8, bpm=84, key="F", scale="dorian")
    mix2, _ = song2.render(loop=True)
    tape2 = _seamless_tape_loop(mix2, seed=208, wow=0.22, flutter=0.16, hiss=0.14, dropouts=0.04, age=0.28)
    _save_mono("cassette_02_jazz", tape2, target_lufs=-18.5, is_loop=True)

    # Cassette 03: driving retro-industrial synth pulse tape
    song3 = lw.compose("industrial_pulse", seed=115, bars=8, bpm=104, key="A", scale="minor")
    mix3, _ = song3.render(loop=True)
    tape3 = _seamless_tape_loop(mix3, seed=215, wow=0.18, flutter=0.24, hiss=0.15, dropouts=0.05, age=0.26)
    _save_mono("cassette_03_synthwave", tape3, target_lufs=-18.0, is_loop=True)


def render_machinery_cues() -> None:
    # 1. Vacuum / pneumatic sorting tube intake suction (~0.68s) — deep hollow air rush, no whistle
    vacuum = lw.design(
        {
            "dur": 0.68,
            "layers": [
                {
                    "type": "preset",
                    "name": "whoosh",
                    "params": {"dur": 0.64, "size": 1.85, "sweep": False},
                    "at": 0.01,
                    "filter": {"kind": "lowpass", "freq": 950.0, "q": 0.7},
                    "gain_db": 0.0,
                    "seed": 32,
                },
                {
                    "type": "noise",
                    "color": "brown",
                    "at": 0.02,
                    "dur": 0.62,
                    "env": [[0.0, 0.0], [0.16, 1.0], [0.46, 0.65], [0.62, 0.0]],
                    "filter": {
                        "kind": "bandpass",
                        "freq": [[0.0, 130.0], [0.30, 380.0], [0.62, 190.0]],
                        "q": 0.85,
                    },
                    "gain_db": -2.5,
                    "seed": 33,
                },
                {
                    "type": "hit",
                    "material": "wood",
                    "size": 1.25,
                    "hardness": 0.25,
                    "ring": 0.08,
                    "rattle": 0.08,
                    "at": 0.44,
                    "dur": 0.22,
                    "filter": {"kind": "lowpass", "freq": 600.0},
                    "gain_db": -20.0,
                    "seed": 34,
                },
            ],
            "fx": {
                "filter": {"kind": "lowpass", "freq": 1050.0, "q": 0.7},
                "reverb": {"rt60": 0.28, "mix": 0.08, "size": 0.45, "damp": 1400.0},
            },
            "peak_db": -2.0,
        },
        seed=30,
    )
    _save_mono("vacuum_intake", vacuum[: int(0.68 * RATE)], target_lufs=-21.5)

    # 2. Pneumatic piston / flipper / bench opener cycle (~0.44s) — muted air puff + damped thud
    pneumatic = lw.design(
        {
            "dur": 0.44,
            "layers": [
                {
                    "type": "preset",
                    "name": "ui_click",
                    "params": {"kind": "tap", "material": "soft", "brightness": 0.25, "size": 1.3},
                    "at": 0.0,
                    "gain_db": -8.0,
                    "seed": 41,
                },
                {
                    "type": "noise",
                    "color": "pink",
                    "at": 0.01,
                    "dur": 0.20,
                    "env": {"attack": 0.006, "hold": 0.015, "decay": 0.055},
                    "filter": [
                        {"kind": "highpass", "freq": 320.0},
                        {"kind": "lowpass", "freq": [[0.0, 1450.0], [0.18, 700.0]], "q": 0.7},
                    ],
                    "gain_db": -3.0,
                    "seed": 42,
                },
                {
                    "type": "hit",
                    "material": "wood",
                    "size": 1.15,
                    "hardness": 0.35,
                    "ring": 0.08,
                    "rattle": 0.14,
                    "at": 0.10,
                    "dur": 0.30,
                    "filter": {"kind": "lowpass", "freq": 750.0},
                    "gain_db": -3.5,
                    "seed": 43,
                },
            ],
            "fx": {
                "filter": {"kind": "lowpass", "freq": 1400.0, "q": 0.7},
                "reverb": {"rt60": 0.22, "mix": 0.06, "size": 0.4, "damp": 1600.0},
            },
            "peak_db": -2.0,
        },
        seed=40,
    )
    _save_mono("pneumatic_cycle", pneumatic[: int(0.44 * RATE)], target_lufs=-22.0)

    # 3. Conveyor analyzer clear / pass cue (~0.18s) — soft, low-fatigue mechanical click-tick
    scanner_clear = lw.design(
        {
            "dur": 0.18,
            "layers": [
                {
                    "type": "preset",
                    "name": "ui_click",
                    "params": {"kind": "toggle_on", "material": "wood", "brightness": 0.32, "size": 1.1, "pitch": 0.78},
                    "at": 0.0,
                    "gain_db": -1.5,
                    "seed": 51,
                },
                {
                    "type": "preset",
                    "name": "notify",
                    "params": {"kind": "message", "tone": "marimba", "pitch": 0.72, "room": 0.05},
                    "at": 0.005,
                    "filter": {"kind": "lowpass", "freq": 950.0, "q": 0.7},
                    "gain_db": -6.0,
                    "seed": 52,
                },
            ],
            "fx": {"filter": {"kind": "lowpass", "freq": 1100.0, "q": 0.7}},
            "peak_db": -3.0,
        },
        seed=50,
    )
    _save_mono("scanner_clear", scanner_clear[: int(0.18 * RATE)], target_lufs=-24.0, fade_out=0.025)

    # 4. Scanner hold / sorting error / claims board update chime (~0.34s) — warm low wooden-chime thud
    scanner_hold = lw.design(
        {
            "dur": 0.34,
            "layers": [
                {
                    "type": "preset",
                    "name": "ui_click",
                    "params": {"kind": "tap", "material": "wood", "brightness": 0.28, "size": 1.2},
                    "at": 0.0,
                    "gain_db": -7.0,
                    "seed": 61,
                },
                {
                    "type": "preset",
                    "name": "notify",
                    "params": {"kind": "error", "tone": "marimba", "pitch": 0.62, "room": 0.1},
                    "at": 0.008,
                    "filter": {"kind": "lowpass", "freq": 850.0, "q": 0.7},
                    "gain_db": 0.0,
                    "seed": 62,
                },
            ],
            "fx": {"filter": {"kind": "lowpass", "freq": 900.0, "q": 0.7}},
            "peak_db": -2.5,
        },
        seed=60,
    )
    _save_mono("scanner_hold", scanner_hold[: int(0.34 * RATE)], target_lufs=-22.5, fade_out=0.03)

    # 5. Warehouse quality alarm (~1.35s) — deep muted industrial horn/buzzer, no piercing siren
    quality_alarm = lw.design(
        {
            "dur": 1.35,
            "layers": [
                {
                    "type": "tone",
                    "wave": "tri",
                    "freq": 245.0,
                    "unison": 2,
                    "spread": 18.0,
                    "at": 0.02,
                    "dur": 0.50,
                    "env": {"adsr": [0.035, 0.06, 0.85, 0.12]},
                    "filter": {"kind": "lowpass", "freq": 620.0, "q": 0.8},
                    "drive": 0.18,
                    "gain_db": 0.0,
                    "seed": 71,
                },
                {
                    "type": "tone",
                    "wave": "tri",
                    "freq": 218.0,
                    "unison": 2,
                    "spread": 18.0,
                    "at": 0.64,
                    "dur": 0.56,
                    "env": {"adsr": [0.035, 0.06, 0.85, 0.16]},
                    "filter": {"kind": "lowpass", "freq": 580.0, "q": 0.8},
                    "drive": 0.18,
                    "gain_db": -0.5,
                    "seed": 72,
                },
                {
                    "type": "preset",
                    "name": "relay",
                    "params": {"clicks": 1, "size": 1.2},
                    "at": 0.0,
                    "filter": {"kind": "lowpass", "freq": 1100.0},
                    "gain_db": -10.0,
                    "seed": 73,
                },
            ],
            "fx": {
                "filter": {"kind": "lowpass", "freq": 720.0, "q": 0.7},
                "reverb": {"rt60": 0.45, "mix": 0.14, "size": 0.75, "damp": 1500.0},
            },
            "peak_db": -2.5,
        },
        seed=70,
    )
    _save_mono("quality_alarm", quality_alarm[: int(1.35 * RATE)], target_lufs=-21.5, fade_out=0.06)


if __name__ == "__main__":
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    render_cassettes()
    render_machinery_cues()
