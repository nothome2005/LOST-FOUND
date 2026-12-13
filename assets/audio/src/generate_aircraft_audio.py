#!/usr/bin/env python3
"""Synthesizes the remaining procedural AN-225 audio cues with lostwave.

Only landing_thud.wav and ramp_hydraulic.wav are generated here.
aircraft_rumble.wav and engine_idle.wav come from recorded audio in
assets/audio/minenoedit/ via process_minenoedit_audio.py and are not touched.
"""

from pathlib import Path

import lostwave as lw
import numpy as np

RATE = 48000
OUT_DIR = Path(__file__).resolve().parent.parent


def _to_mono(signal: np.ndarray) -> np.ndarray:
    arr = np.asarray(signal, dtype=np.float64)
    return arr.mean(axis=1) if arr.ndim == 2 else arr


def _save_mono(name: str, signal: np.ndarray, target_lufs: float = -15.5) -> None:
    mono = _to_mono(signal)
    mono = lw.loudness.normalize(mono, target=target_lufs, ceil_db=-1.0)
    mono = lw.fade(mono, 0.002, 0.03)
    path = OUT_DIR / name
    lw.write_wav(path, mono, bits=16, sr=RATE)
    lufs = lw.loudness.lufs(mono)
    tp = lw.loudness.true_peak_db(mono)
    print(f"WROTE {path}  {len(mono) / RATE:.2f}s  LUFS={lufs:+.1f}  TP={tp:+.1f} dBTP")


def landing_thud(seed: int = 17) -> None:
    """Heavy AN-225 main-gear touchdown shockwave heard from the hangar."""
    spec = {
        "dur": 2.6,
        "layers": [
            {
                "type": "preset",
                "name": "impact",
                "params": {"size": 2.6, "dur": 2.5, "metal": 0.22, "room": 0.4},
                "gain_db": 0.0,
                "seed": seed,
            },
            {
                "type": "hit",
                "material": "stone",
                "size": 3.0,
                "hardness": 0.25,
                "ring": 0.55,
                "rattle": 0.35,
                "dur": 2.4,
                "gain_db": -4.0,
                "seed": seed + 1,
            },
            {
                "type": "preset",
                "name": "explosion",
                "params": {
                    "size": 1.8,
                    "distance": 0.65,
                    "dur": 2.5,
                    "debris": False,
                    "kind": "blast",
                    "drive": 0.35,
                    "shockwave": 0.4,
                },
                "filter": {"kind": "lowpass", "freq": 175.0, "q": 0.7},
                "gain_db": -6.5,
                "seed": seed + 2,
            },
        ],
        "fx": {
            "reverb": {"rt60": 1.15, "mix": 0.20, "size": 1.25, "damp": 2400.0},
        },
        "peak_db": -1.5,
    }
    sig = lw.design(spec, seed=seed)
    target_len = int(2.6 * RATE)
    sig = sig[:target_len]
    _save_mono("landing_thud.wav", sig, target_lufs=-15.0)


def ramp_hydraulic(seed: int = 23) -> None:
    """7-second AN-225 rear cargo ramp hydraulic cycle with unlatch and touchdown clunks."""
    spec = {
        "dur": 7.0,
        "layers": [
            # Initial heavy mechanical unlatch clunk
            {
                "type": "hit",
                "material": "metal",
                "size": 1.35,
                "hardness": 0.65,
                "ring": 0.32,
                "rattle": 0.42,
                "at": 0.03,
                "dur": 0.65,
                "gain_db": -1.5,
                "seed": seed + 1,
            },
            {
                "type": "preset",
                "name": "relay",
                "params": {"clicks": 1, "size": 1.5},
                "at": 0.01,
                "gain_db": -6.0,
                "seed": seed + 2,
            },
            # Continuous pressurized hydraulic fluid hiss
            {
                "type": "noise",
                "color": "pink",
                "at": 0.12,
                "dur": 6.40,
                "env": [[0.0, 0.0], [0.35, 0.95], [5.85, 0.85], [6.40, 0.0]],
                "filter": [
                    {"kind": "bandpass", "freq": [[0.0, 480.0], [1.4, 1550.0], [5.5, 1150.0], [6.4, 520.0]], "q": 1.3},
                    {"kind": "highpass", "freq": 240.0},
                ],
                "gain_db": -4.5,
                "seed": seed + 3,
            },
            # Steel cable / hydraulic winch mechanical friction texture
            {
                "type": "preset",
                "name": "rope",
                "params": {"dur": 6.1, "pitch": 195.0, "rough": 0.45, "material": "metal", "room": 0.15},
                "at": 0.22,
                "env": [[0.0, 0.0], [0.4, 1.0], [5.5, 0.9], [6.1, 0.0]],
                "filter": {"kind": "lowpass", "freq": 2300.0},
                "gain_db": -9.5,
                "seed": seed + 4,
            },
            # Hydraulic pump motor low hum
            {
                "type": "tone",
                "wave": "saw",
                "freq": [[0.0, 74.0], [1.2, 94.0], [5.6, 88.0], [6.3, 68.0]],
                "unison": 2,
                "spread": 14.0,
                "at": 0.15,
                "dur": 6.30,
                "env": [[0.0, 0.0], [0.4, 0.9], [5.7, 0.85], [6.3, 0.0]],
                "filter": {"kind": "lowpass", "freq": 290.0, "q": 1.1},
                "drive": 0.25,
                "gain_db": -10.5,
                "seed": seed + 5,
            },
            # Final heavy ramp touchdown / lock clunk
            {
                "type": "preset",
                "name": "impact",
                "params": {"size": 1.45, "dur": 0.65, "metal": 0.55, "room": 0.2},
                "at": 6.32,
                "gain_db": -1.0,
                "seed": seed + 6,
            },
        ],
        "fx": {
            "reverb": {"rt60": 0.75, "mix": 0.14, "size": 1.0, "damp": 3200.0},
        },
        "peak_db": -1.5,
    }
    sig = lw.design(spec, seed=seed)
    target_len = int(7.0 * RATE)
    if len(sig) > target_len:
        sig = sig[:target_len]
    elif len(sig) < target_len:
        pad = np.zeros((target_len - len(sig),) + sig.shape[1:], dtype=np.float64)
        sig = np.concatenate([sig, pad], axis=0)
    _save_mono("ramp_hydraulic.wav", sig, target_lufs=-16.0)


if __name__ == "__main__":
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    landing_thud()
    ramp_hydraulic()
