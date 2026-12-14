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


if __name__ == "__main__":
    render("paper", [brush(0, .075, 1700, -3), brush(.016, .078, 880, -6),
                     tap(.011, .49, .16, -17)], .105, -24., 407)
    render("stamp", [tap(.002, .93, .56, -1), tap(.026, .58, .32, -7),
                     brush(.004, .094, 1350, -8)], .145, -21.5, 408)
    render("stop", [tap(.002, 1.45, .18, -2), tap(.047, 1.52, .15, -6)],
           .16, -24., 409)
