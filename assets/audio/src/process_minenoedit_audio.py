#!/usr/bin/env python3
"""Slices, cleans, and normalizes raw downloads from assets/audio/minenoedit into assets/audio."""

import os
import shutil
import subprocess
import tempfile
import wave

import numpy as np

RATE = 44100
SRC_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "minenoedit")
OUT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _decode_stereo(filename: str) -> np.ndarray:
    path = os.path.join(SRC_DIR, filename)
    ffmpeg = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if ffmpeg is None:
        raise RuntimeError("ffmpeg is required to decode %s" % path)
    temp_dir = tempfile.mkdtemp(prefix="lf_mine_st_")
    decoded = os.path.join(temp_dir, "decoded.wav")
    try:
        subprocess.run(
            [ffmpeg, "-y", "-v", "error", "-i", path, "-ac", "2", "-ar", str(RATE),
             "-acodec", "pcm_s16le", decoded],
            check=True,
        )
        with wave.open(decoded, "rb") as handle:
            raw = handle.readframes(handle.getnframes())
        return np.frombuffer(raw, dtype="<i2").astype(np.float64).reshape(-1, 2) / 32768.0
    finally:
        shutil.rmtree(temp_dir, ignore_errors=True)


def _write_ogg_stereo(name: str, signal: np.ndarray, quality: int = 5) -> None:
    path = os.path.join(OUT_DIR, name)
    ffmpeg = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if ffmpeg is None:
        raise RuntimeError("ffmpeg is required to encode %s" % path)
    temp_dir = tempfile.mkdtemp(prefix="lf_ogg_")
    source = os.path.join(temp_dir, "source.wav")
    data = np.clip(signal, -1.0, 1.0)
    with wave.open(source, "wb") as handle:
        handle.setnchannels(2)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes((data * 32767.0).astype("<i2").tobytes())
    try:
        subprocess.run([ffmpeg, "-y", "-v", "error", "-i", source, "-c:a", "libvorbis",
                        "-q:a", str(quality), path], check=True)
    finally:
        shutil.rmtree(temp_dir, ignore_errors=True)
    print("WROTE %s  %.3fs" % (path, len(signal) / RATE))


def _loop_wrap_stereo(signal: np.ndarray, crossfade_s: float) -> np.ndarray:
    fade = int(RATE * crossfade_s)
    loop = signal[:-fade].copy()
    tail = signal[len(loop):]
    phase = np.linspace(np.pi * 0.5, 0.0, fade)[:, None]
    head = loop[:fade].copy()
    loop[:fade] = head * np.cos(phase) + tail * np.sin(phase)
    return loop


def _decode_mono(filename: str) -> np.ndarray:
    path = os.path.join(SRC_DIR, filename)
    ffmpeg = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if ffmpeg is None:
        raise RuntimeError("ffmpeg is required to decode %s" % path)
    temp_dir = tempfile.mkdtemp(prefix="lf_mine_")
    decoded = os.path.join(temp_dir, "decoded.wav")
    try:
        subprocess.run(
            [ffmpeg, "-y", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE),
             "-acodec", "pcm_s16le", decoded],
            check=True,
        )
        with wave.open(decoded, "rb") as handle:
            raw = handle.readframes(handle.getnframes())
        return np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
    finally:
        shutil.rmtree(temp_dir, ignore_errors=True)


def _write_wav(name: str, signal: np.ndarray) -> None:
    path = os.path.join(OUT_DIR, name)
    data = np.clip(signal, -1.0, 1.0)
    with wave.open(path, "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes((data * 32767.0).astype("<i2").tobytes())
    print("WROTE %s  %.3fs" % (path, len(signal) / RATE))


def _biquad_highpass(signal: np.ndarray, cutoff_hz: float) -> np.ndarray:
    w0 = 2.0 * np.pi * cutoff_hz / RATE
    alpha = np.sin(w0) / (2.0 * 0.7071)
    cos_w0 = np.cos(w0)
    a0 = 1.0 + alpha
    b0 = (1.0 + cos_w0) * 0.5 / a0
    b1 = -(1.0 + cos_w0) / a0
    b2 = b0
    a1 = -2.0 * cos_w0 / a0
    a2 = (1.0 - alpha) / a0
    out = np.empty_like(signal)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(len(signal)):
        v = signal[i]
        r = b0 * v + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1 = x1, v
        y2, y1 = y1, r
        out[i] = r
    return out


def _biquad_lowpass(signal: np.ndarray, cutoff_hz: float) -> np.ndarray:
    w0 = 2.0 * np.pi * cutoff_hz / RATE
    alpha = np.sin(w0) / (2.0 * 0.7071)
    cos_w0 = np.cos(w0)
    a0 = 1.0 + alpha
    b0 = (1.0 - cos_w0) * 0.5 / a0
    b1 = (1.0 - cos_w0) / a0
    b2 = b0
    a1 = -2.0 * cos_w0 / a0
    a2 = (1.0 - alpha) / a0
    out = np.empty_like(signal)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(len(signal)):
        v = signal[i]
        r = b0 * v + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1 = x1, v
        y2, y1 = y1, r
        out[i] = r
    return out


def _fade_in(signal: np.ndarray, seconds: float) -> np.ndarray:
    count = min(len(signal), int(RATE * seconds))
    if count > 0:
        signal[:count] *= np.linspace(0.0, 1.0, count)
    return signal


def _fade_out(signal: np.ndarray, seconds: float) -> np.ndarray:
    count = min(len(signal), int(RATE * seconds))
    if count > 0:
        signal[-count:] *= np.linspace(1.0, 0.0, count)
    return signal


def _normalize(signal: np.ndarray, peak: float) -> np.ndarray:
    top = float(np.max(np.abs(signal)))
    return signal / top * peak if top > 0.0 else signal


def _normalize_rms(signal: np.ndarray, level_db: float, peak_limit: float) -> np.ndarray:
    rms = float(np.sqrt(np.mean(np.square(signal))))
    if rms <= 0.0:
        return signal
    scaled = signal * (10.0 ** (level_db / 20.0) / rms)
    top = float(np.max(np.abs(scaled)))
    return scaled * (peak_limit / top) if top > peak_limit else scaled


def _loop_wrap(signal: np.ndarray, crossfade_s: float) -> np.ndarray:
    fade = int(RATE * crossfade_s)
    anchor = len(signal) - fade
    span = int(RATE * 0.005)
    crossing = anchor + int(np.argmin(np.abs(signal[anchor - span:anchor + span + 1]))) - span
    loop = signal[:crossing].copy()
    tail = signal[crossing:crossing + fade]
    phase = np.linspace(np.pi * 0.5, 0.0, len(tail))
    head = loop[:len(tail)].copy()
    loop[:len(tail)] = head * np.cos(phase) + tail * np.sin(phase)
    return loop


def process_padlock() -> None:
    sig = _decode_mono("445779__ddt197__padlock.wav")
    unlock_cuts = (
        (2.705, 0.22),
        (6.755, 0.24),
        (10.490, 0.22),
        (14.000, 0.24),
    )
    for idx, (t, dur) in enumerate(unlock_cuts, start=1):
        seg = sig[int(t * RATE):int((t + dur) * RATE)].copy()
        seg = _biquad_highpass(seg, 120.0)
        seg = _fade_in(_fade_out(seg, 0.05), 0.002)
        _write_wav(f"padlock_unlock_{idx}.wav", _normalize(seg, 0.85))

    rattle_cuts = (
        (0.700, 0.18),
        (4.750, 0.16),
        (12.475, 0.16),
    )
    for idx, (t, dur) in enumerate(rattle_cuts, start=1):
        seg = sig[int(t * RATE):int((t + dur) * RATE)].copy()
        seg = _biquad_highpass(seg, 150.0)
        seg = _fade_in(_fade_out(seg, 0.04), 0.002)
        _write_wav(f"padlock_rattle_{idx}.wav", _normalize(seg, 0.72))


def process_coffee() -> None:
    sig = _decode_mono("786642__true_killian__soda-pouring-4.m4a")
    # Skip the 4.25s bottle/can transient and low-pass at 1750 Hz to remove carbonation fizz.
    cuts = (
        (4.38, 6.58, 0.030, 0.35),
        (4.62, 6.92, 0.045, 0.40),
    )
    for idx, (start_s, end_s, fi, fo) in enumerate(cuts, start=1):
        seg = sig[int(start_s * RATE):int(end_s * RATE)].copy()
        seg = _biquad_highpass(seg, 140.0)
        seg = _biquad_lowpass(seg, 1750.0)
        seg = _fade_in(_fade_out(seg, fo), fi)
        _write_wav(f"coffee_pour_{idx}.wav", _normalize_rms(seg, -21.0, 0.78))

    # Extract clean steady carbonation fizz (25.0s-31.0s) from Guardian2433 soda recording.
    fizz_sig = _decode_mono("268892__guardian2433__pouring-20-oz-soda-into-big-root-beer-mug.wav")
    fizz = fizz_sig[int(25.00 * RATE):int(31.00 * RATE)].copy()
    fizz = _biquad_highpass(fizz, 100.0)
    fizz = _loop_wrap(fizz, 0.40)
    _write_wav("soda_fizz.wav", _normalize_rms(fizz, -28.0, 0.45))


def process_motors() -> None:
    sig = _decode_mono("680074__damonhd__motor-noises-small-variable-speed.flac")

    turtle = sig[int(1.20 * RATE):int(4.80 * RATE)].copy()
    turtle = _biquad_highpass(turtle, 85.0)
    turtle = _biquad_lowpass(turtle, 4500.0)
    turtle = _loop_wrap(turtle, 0.30)
    _write_wav("turtle_motor_loop.wav", _normalize_rms(turtle, -18.5, 0.75))

    fan = sig[int(20.50 * RATE):int(24.10 * RATE)].copy()
    fan = _biquad_highpass(fan, 90.0)
    fan = _biquad_lowpass(fan, 2800.0)
    fan = _loop_wrap(fan, 0.35)
    _write_wav("desk_fan_loop.wav", _normalize_rms(fan, -23.0, 0.65))


def process_aircraft() -> None:
    sig = _decode_mono("851222__joancalsina__jet-fighter-flyby-over-bardenas-reales-spain.m4a")

    rumble = sig[int(25.20 * RATE):int(32.80 * RATE)].copy()
    rumble = _biquad_highpass(rumble, 35.0)
    rumble = _biquad_lowpass(rumble, 2400.0)
    rumble = _fade_in(_fade_out(rumble, 0.80), 0.40)
    _write_wav("aircraft_rumble.wav", _normalize_rms(rumble, -15.0, 0.88))

    # Extended 21-second continuous approach-through-rollout flyby for tense landing sequences.
    approach = sig[int(22.50 * RATE):int(43.50 * RATE)].copy()
    approach = _biquad_highpass(approach, 32.0)
    approach = _biquad_lowpass(approach, 2600.0)
    approach = _fade_in(_fade_out(approach, 1.20), 0.35)
    _write_wav("aircraft_approach.wav", _normalize_rms(approach, -14.5, 0.90))

    idle = sig[int(36.50 * RATE):int(42.50 * RATE)].copy()
    idle = _biquad_highpass(idle, 35.0)
    idle = _biquad_lowpass(idle, 950.0)
    idle = _loop_wrap(idle, 0.50)
    _write_wav("engine_idle.wav", _normalize_rms(idle, -17.0, 0.78))


def process_wind_ambience() -> None:
    sig = _decode_stereo(
        "816302__sounds_from_palestine__breeze-in-the-garden-ambient-wind-with-distant-city-noise.wav"
    )
    # Skip the louder 10..15s gust and wrap 18..122s into a 100s seamless stereo bed.
    trimmed = sig[int(18.0 * RATE):int(122.0 * RATE)].copy()
    loop = _loop_wrap_stereo(trimmed, 4.0)
    _write_ogg_stereo("outdoor_wind_bed.ogg", _normalize_rms(loop, -21.0, 0.85))


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    process_padlock()
    process_coffee()
    process_motors()
    process_aircraft()
    process_wind_ambience()
