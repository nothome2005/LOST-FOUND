"""Deterministic archive UI cues. Render with lostwave 0.5.0."""
from pathlib import Path
import lostwave as lw
import numpy as np

OUT = Path(__file__).resolve().parents[1]
RATE = 48000


def brush(at, duration, frequency, gain):
    return dict(type="noise", color="pink", at=at, dur=duration,
                env=[[0, 0], [duration * .24, 1], [duration * .58, .55], [duration, 0]],
                filter=dict(kind="bandpass", freq=frequency, q=.72), gain_db=gain)


def tap(at, size, hardness, gain):
    return dict(type="hit", material="wood", size=size, hardness=hardness,
                ring=.055, rattle=.01, at=at, dur=.09, gain_db=gain,
                filter=dict(kind="lowpass", freq=3100, q=.7))


def render(name, layers, duration, level, seed):
    sound = lw.design(dict(dur=duration, layers=layers), seed=seed)
    mono = np.asarray(sound, dtype=np.float64)
    if mono.ndim == 2:
        mono = mono.mean(axis=1)
    mono = lw.fade(mono, .001, .022)
    mono = lw.loudness.normalize(mono, target=level, ceil_db=-1., loop=False)
    assert np.isfinite(mono).all() and len(mono) == round(duration * RATE)
    lw.write_wav(OUT / f"ui_{name}.wav", mono, bits=16, sr=RATE)
    print(name, len(mono), lw.loudness.lufs(mono), lw.loudness.true_peak_db(mono))


def render_mission_banner(seed: int = 415) -> None:
    duration = 2.2
    layers = [
        dict(type="preset", name="impact",
             params=dict(size=2.0, dur=1.2, metal=0.25, room=0.35),
             at=0.0, gain_db=-1.5, seed=seed + 1),
        dict(type="hit", material="metal", size=1.05, hardness=0.72,
             ring=0.22, rattle=0.15, at=0.03, dur=0.4, gain_db=-5.5, seed=seed + 2),
        dict(type="tone", wave="saw", freq=110.0, unison=3, spread=10.0,
             at=0.04, dur=2.0, env=[[0.0, 0.0], [0.16, 1.0], [1.4, 0.62], [2.0, 0.0]],
             filter=dict(kind="lowpass", freq=[[0.0, 380.0], [0.28, 1750.0], [2.0, 540.0]], q=0.9),
             gain_db=-6.0, seed=seed + 3),
        dict(type="tone", wave="saw", freq=164.81, unison=2, spread=8.0,
             at=0.08, dur=1.9, env=[[0.0, 0.0], [0.18, 0.85], [1.3, 0.55], [1.9, 0.0]],
             filter=dict(kind="lowpass", freq=1600.0, q=0.8),
             gain_db=-8.0, seed=seed + 4),
        dict(type="tone", wave="tri", freq=261.63,
             at=0.18, dur=1.75, env=[[0.0, 0.0], [0.22, 0.72], [1.3, 0.45], [1.75, 0.0]],
             gain_db=-9.5, seed=seed + 5),
    ]
    sound = lw.design(
        dict(dur=duration, layers=layers,
             fx=dict(reverb=dict(rt60=1.25, mix=0.22, size=1.1, damp=2900.0))),
        seed=seed,
    )
    mono = np.asarray(sound, dtype=np.float64)
    if mono.ndim == 2:
        mono = mono.mean(axis=1)
    target_len = round(duration * RATE)
    if len(mono) > target_len:
        mono = mono[:target_len]
    elif len(mono) < target_len:
        mono = np.concatenate([mono, np.zeros(target_len - len(mono), dtype=np.float64)])
    mono = lw.fade(mono, 0.002, 0.06)
    mono = lw.loudness.normalize(mono, target=-16.5, ceil_db=-1.0, loop=False)
    assert np.isfinite(mono).all() and len(mono) == target_len
    lw.write_wav(OUT / "ui_mission_banner.wav", mono, bits=16, sr=RATE)
    print("mission_banner", len(mono), lw.loudness.lufs(mono), lw.loudness.true_peak_db(mono))


if __name__ == "__main__":
    render("paper", [brush(0, .075, 1700, -3), brush(.016, .078, 880, -6),
                     tap(.011, .49, .16, -17)], .105, -24., 407)
    render("stamp", [tap(.002, .93, .56, -1), tap(.026, .58, .32, -7),
                     brush(.004, .094, 1350, -8)], .145, -21.5, 408)
    render("stop", [tap(.002, 1.45, .18, -2), tap(.047, 1.52, .15, -6)],
           .16, -24., 409)
    render_mission_banner()
