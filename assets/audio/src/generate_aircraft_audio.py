#!/usr/bin/env python3
"""Synthesizes the aircraft ambience and ramp hydraulic sounds used by the AN-225 scene."""

import os
import wave

import numpy as np

RATE = 44100
OUT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RNG = np.random.default_rng(7)


def _noise_loop(seconds: float, high_hz: float, order: int = 2) -> np.ndarray:
    """Returns circular low-passed noise that loops without a seam."""
    count = int(RATE * seconds)
    spectrum = np.fft.rfft(RNG.standard_normal(count))
    freqs = np.fft.rfftfreq(count, 1.0 / RATE)
    gain = 1.0 / np.sqrt(1.0 + (freqs / high_hz) ** (2 * order))
    return np.fft.irfft(spectrum * gain, count)


def _band_noise(seconds: float, low_hz: float, high_hz: float, order: int = 2) -> np.ndarray:
    count = int(RATE * seconds)
    spectrum = np.fft.rfft(RNG.standard_normal(count))
    freqs = np.fft.rfftfreq(count, 1.0 / RATE)
    high = 1.0 / np.sqrt(1.0 + (freqs / high_hz) ** (2 * order))
    low = 1.0 / np.sqrt(1.0 + (low_hz / np.maximum(freqs, 1.0)) ** (2 * order))
    return np.fft.irfft(spectrum * high * low, count)


def _loop_tone(freq: float, seconds: float, phase: float = 0.0) -> np.ndarray:
    snapped = round(freq * seconds) / seconds
    time = np.arange(int(RATE * seconds)) / RATE
    return np.sin(2.0 * np.pi * snapped * time + phase)


def _normalize(signal: np.ndarray, peak: float) -> np.ndarray:
    top = float(np.max(np.abs(signal)))
    return signal / top * peak if top > 0.0 else signal


def _save(name: str, signal: np.ndarray) -> None:
    path = os.path.join(OUT_DIR, name)
    data = np.clip(signal, -1.0, 1.0)
    with wave.open(path, "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes((data * 32767.0).astype("<i2").tobytes())
    print("WROTE", path)


def engine_idle() -> None:
    seconds = 8.0
    time = np.arange(int(RATE * seconds)) / RATE
    rumble = _noise_loop(seconds, 120.0, 3) * 0.55
    hiss = _band_noise(seconds, 500.0, 5200.0, 2) * 0.05
    hum = np.zeros_like(time)
    for freq, amp in ((30.0, 0.30), (45.0, 0.24), (60.0, 0.18), (90.0, 0.12), (135.0, 0.07)):
        hum += _loop_tone(freq, seconds) * amp
    beat = 0.78 + 0.22 * _loop_tone(1.5, seconds)
    whine = (_loop_tone(1200.0, seconds, 0.7) * 0.030
             + _loop_tone(1800.0, seconds, 2.1) * 0.016)
    whine *= 0.8 + 0.2 * _loop_tone(0.5, seconds)
    _save("engine_idle.wav", _normalize((rumble + hiss + hum * beat + whine), 0.72))


def aircraft_rumble() -> None:
    seconds = 7.0
    time = np.arange(int(RATE * seconds)) / RATE
    body = _noise_loop(seconds, 85.0, 3) * 0.85
    sub = (_loop_tone(24.0, seconds) * 0.34
           + _loop_tone(32.0, seconds) * 0.26
           + _loop_tone(48.0, seconds) * 0.18)
    swell = 0.55 + 0.45 * _loop_tone(0.75, seconds, -1.4)
    flutter = 0.9 + 0.1 * _loop_tone(9.0, seconds)
    _save("aircraft_rumble.wav", _normalize((body * flutter + sub) * swell, 0.78))


def landing_thud() -> None:
    seconds = 2.6
    time = np.arange(int(RATE * seconds)) / RATE
    boom = np.sin(2.0 * np.pi * (46.0 * time - 9.0 * time * time)) * np.exp(-time / 0.55)
    thump = _band_noise(seconds, 30.0, 220.0, 2) * np.exp(-time / 0.30)
    ring = np.sin(2.0 * np.pi * 82.0 * time) * np.exp(-time / 0.9) * 0.18
    _save("landing_thud.wav", _normalize(boom * 0.85 + thump * 0.8 + ring, 0.85))


def ramp_hydraulic() -> None:
    seconds = 7.0
    time = np.arange(int(RATE * seconds)) / RATE
    swell = np.clip(time / 0.45, 0.0, 1.0) * np.clip((seconds - time) / 0.8, 0.0, 1.0)
    hiss = _band_noise(seconds, 260.0, 3400.0, 2) * swell
    hiss *= 0.82 + 0.18 * np.sin(2.0 * np.pi * 11.0 * time)
    sweep = 82.0 + 34.0 * np.clip(time / 6.0, 0.0, 1.0)
    phase = 2.0 * np.pi * np.cumsum(sweep) / RATE
    motor = np.sin(phase) * swell * 0.22
    motor *= 0.8 + 0.2 * np.sin(2.0 * np.pi * 6.0 * time)
    clunk = np.zeros_like(time)
    for moment in (0.03, 6.45):
        offset = np.maximum(time - moment, 0.0)
        gate = (time >= moment).astype(float)
        clunk += (np.sin(2.0 * np.pi * 58.0 * offset) * np.exp(-offset / 0.16)
                  + _band_noise(seconds, 40.0, 500.0, 2) * np.exp(-offset / 0.07) * 0.8) * gate
    _save("ramp_hydraulic.wav", _normalize(hiss * 0.75 + motor + clunk * 0.7, 0.82))


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    engine_idle()
    aircraft_rumble()
    landing_thud()
    ramp_hydraulic()
