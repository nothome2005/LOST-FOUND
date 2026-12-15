#!/usr/bin/env python3
"""Cuts the wall-clock tick pair and the looping bag-zipper takes from the raw recordings.

The clock source is a 31 s recording of a quartz wall clock ticking once per second.
It is split into a clean tick and tock so WallClock can alternate them in sync with
the second hand. The main zipper recording holds four separate pulls; the three
longest are trimmed and crossfaded into seamless loops. Two extra recordings hold
short zip strokes; their strokes are level-matched, joined into longer textures and
wrapped into more loop takes so BaggageLock has a wider random pool while the
player drags the slider. The footstep recordings are split into single steps, and
the lock recording is cut into individual combination-dial clicks, the louder
release clunks used when the code opens the lock, and two crisp snaps for the
metal case's toggle latches. Two more zipper recordings widen
the drag pool, the door recording is split into hinge creaks and the closing
slam with its latch rattle, the suitcase handle recording yields the clean
two-stage release clicks played when a lid starts to open, and the jacket foley
recording yields soft swishes for the workbench camera transition plus cloth
rustles for handling fabric bags. The cardboard box drop becomes the thud of a
bag set down, and the thirteen-hit recording supplies varied strikes for a
thrown bag landing. The garden recording becomes the seamless stereo outdoor
loop with wind, foliage, chickens and the cracking garage roof, and the chain
motor take is trimmed into the loop of the archive crane winch plus the short
slide of the archive hatch leaves.

Put the raw downloads into ``assets/audio/src/source`` and run this file.
MP3, M4A and non-44.1 kHz sources are decoded with an ``ffmpeg`` executable (set
the ``FFMPEG`` environment variable when it is not on PATH). Outputs land in
``assets/audio``.
"""

import os
import shutil
import subprocess
import tempfile
import wave

import numpy as np

RATE = 44100
SRC_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "source")
OUT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLOCK_SOURCE = os.path.join(SRC_DIR, "clock_ticking.mp3")
ZIPPER_SOURCE = os.path.join(SRC_DIR, "zipper_pull.wav")
ZIPPER_SOFT_SOURCE = os.path.join(SRC_DIR, "zipper_zip_soft.wav")
ZIPPER_SHARP_SOURCE = os.path.join(SRC_DIR, "zipper_zip_sharp.wav")
ZIPPER_VARIETY_SOURCE = os.path.join(SRC_DIR, "zipper_variety.wav")
ZIPPER_JACKET_SOURCE = os.path.join(SRC_DIR, "zipper_jacket.wav")
FOOTSTEP_SOFT_SOURCE = os.path.join(SRC_DIR, "footsteps_soft.wav")
FOOTSTEP_METAL_SOURCE = os.path.join(SRC_DIR, "footsteps_metal.wav")
LOCK_SOURCE = os.path.join(SRC_DIR, "lock_clicking.m4a")
DOOR_SOURCE = os.path.join(SRC_DIR, "door_metal.wav")
BAG_HANDLE_SOURCE = os.path.join(SRC_DIR, "bag_handle.wav")
CLOTH_SOURCE = os.path.join(SRC_DIR, "cloth_movement.wav")
CARDBOARD_DROP_SOURCE = os.path.join(SRC_DIR, "cardboard_drop.wav")
CARDBOARD_HITS_SOURCE = os.path.join(SRC_DIR, "cardboard_hits.wav")
AMBIENCE_SOURCE = os.path.join(SRC_DIR, "garden_ambience.wav")
CRANE_MOTOR_SOURCE = os.path.join(SRC_DIR, "crane_motor.wav")

CLOCK_PEAK = 0.8
ZIPPER_PEAK = 0.85
ZIPPER_LEVEL_DB = -19.5
ZIPPER_HIGHPASS_HZ = 90.0
CLOCK_HIGHPASS_HZ = 110.0
ZIPPER_CROSSFADE_S = 0.08
ZIPPER_JOIN_CROSSFADE_S = 0.04
ZIPPER_ZERO_SEARCH_S = 0.005
ZIPPER_TARGET_LENGTH_S = 1.1
ZIPPER_STROKE_THRESHOLD = 0.02
ZIPPER_STROKE_MIN_S = 0.15
ZIPPER_STROKE_GAP_S = 0.15

FOOTSTEP_PEAK = 0.55
FOOTSTEP_LENGTH_S = 0.28
FOOTSTEP_RUN_LENGTH_S = 0.22
FOOTSTEP_SOFT_LEVEL_DB = -27.5
FOOTSTEP_SOFT_RUN_LEVEL_DB = -25.8
FOOTSTEP_METAL_LEVEL_DB = -26.5
FOOTSTEP_METAL_RUN_LEVEL_DB = -24.8
FOOTSTEP_HIGHPASS_HZ = 75.0
FOOTSTEP_THRESHOLD = 0.2

LOCK_DIAL_PEAK = 0.7
LOCK_UNLOCK_PEAK = 0.85
LATCH_CLICK_PEAK = 0.8
LOCK_DIAL_TIMES = (32.16, 34.44, 35.66, 45.78)
LATCH_CLICK_TIMES = (42.171, 141.730)
LOCK_UNLOCK_TIMES = (92.89, 121.19)
LOCK_DIAL_HIGHPASS_HZ = 100.0
LOCK_UNLOCK_HIGHPASS_HZ = 50.0

DOOR_HINGE_PEAK = 0.6
DOOR_CLOSE_PEAK = 0.85
DOOR_HINGE_HIGHPASS_HZ = 180.0
DOOR_CLOSE_HIGHPASS_HZ = 80.0
DOOR_HINGE_CUTS = ((0.52, 0.45), (7.31, 0.40))
DOOR_CLOSE_CUTS = ((3.72, 0.58), (7.71, 0.49))

BAG_OPEN_PEAK = 0.75
BAG_OPEN_HIGHPASS_HZ = 90.0
# Two-stage releases: a soft catch tick followed by the handle clack and rattle.
BAG_OPEN_CUTS = ((4.819, 0.42), (25.123, 0.38), (26.194, 0.36), (30.774, 0.40))

CLOTH_HIGHPASS_HZ = 140.0
CLOTH_SWISH_LEVEL_DB = -27.0
CLOTH_SWISH_PEAK = 0.55
CLOTH_RUSTLE_LEVEL_DB = -23.0
CLOTH_RUSTLE_PEAK = 0.7
# Jacket swells for the workbench camera slide: (start, end, fade-in, fade-out).
CLOTH_SWISH_CUTS = (
    (0.24, 1.00, 0.010, 0.24),
    (4.56, 5.14, 0.010, 0.20),
    (12.82, 13.45, 0.010, 0.22),
)
# Full fabric movements for lifting and setting down the soft bags.
CLOTH_RUSTLE_CUTS = (
    (1.72, 2.42, 0.020, 0.18),
    (12.83, 13.60, 0.020, 0.20),
    (14.44, 15.12, 0.050, 0.22),
    (15.50, 16.60, 0.080, 0.30),
)

BAG_DROP_PEAK = 0.85
BAG_DROP_HIGHPASS_HZ = 55.0
# The single soft-surface drop: (landing time, cut length, fade-out length).
BAG_DROP_CUT = (0.020, 0.62, 0.30)
# Dullest box knocks reused as alternate set-down thuds.
BAG_DROP_KNOCK_TIMES = (4.306, 4.977)
BAG_DROP_KNOCK_LENGTH_S = 0.30

BAG_HIT_LEVEL_DB = -17.0
BAG_HIT_PEAK = 0.9
BAG_HIT_HIGHPASS_HZ = 55.0
# Hits sit 0.23..0.9 s apart, so the cut stays short of the next strike.
BAG_HIT_LENGTH_S = 0.24
# Varied strikes for a thrown bag landing: soft thud, sharp tap, hard smack,
# light knock and deep hit.
BAG_HIT_TIMES = (0.024, 0.339, 2.171, 3.392, 4.648)

AMBIENCE_LEVEL_DB = -21.0
AMBIENCE_PEAK = 0.85
AMBIENCE_CROSSFADE_S = 3.0

CRANE_MOTOR_LEVEL_DB = -16.5
CRANE_MOTOR_PEAK = 0.9
CRANE_MOTOR_CUT = (37.5, 42.5)
CRANE_MOTOR_CROSSFADE_S = 0.3
CRANE_MOTOR_HIGHPASS_HZ = 45.0
MECHANISM_LIMIT_CEILING = 0.6
MECHANISM_LIMIT_PASSES = 2

HATCH_SLIDE_LEVEL_DB = -18.0
HATCH_SLIDE_PEAK = 0.8
HATCH_SLIDE_CUT = (45.0, 47.52)
HATCH_SLIDE_SPEED = 1.12
HATCH_SLIDE_HIGHPASS_HZ = 90.0
HATCH_SLIDE_FADE_IN_S = 0.1
HATCH_SLIDE_FADE_OUT_S = 0.3


def _read_wav(path):
    """Loads a PCM wav as mono float64 samples in the -1..1 range."""
    with wave.open(path, "rb") as handle:
        width = handle.getsampwidth()
        raw = handle.readframes(handle.getnframes())
        if width == 2:
            data = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
        elif width == 3:
            bytes_24 = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 3).astype(np.int32)
            value = bytes_24[:, 0] | (bytes_24[:, 1] << 8) | (bytes_24[:, 2] << 16)
            value = np.where(value >= (1 << 23), value - (1 << 24), value)
            data = value.astype(np.float64) / float(1 << 23)
        else:
            raise ValueError("Unsupported sample width: %d" % width)
        if handle.getnchannels() > 1:
            data = data.reshape(-1, handle.getnchannels()).mean(axis=1)
        if handle.getframerate() != RATE:
            raise ValueError("Source must be %d Hz, got %d" % (RATE, handle.getframerate()))
        return data


def _decode_with_ffmpeg(path, channels=1):
    """Decodes any input into a temporary 16-bit 44.1 kHz wav through ffmpeg."""
    ffmpeg = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if ffmpeg is None:
        raise RuntimeError("ffmpeg is required to decode %s; set the FFMPEG variable" % path)
    temp_dir = tempfile.mkdtemp(prefix="lf_audio_")
    decoded = os.path.join(temp_dir, "decoded.wav")
    subprocess.run(
        [ffmpeg, "-y", "-v", "error", "-i", path, "-ac", str(channels), "-ar", str(RATE),
         "-acodec", "pcm_s16le", decoded],
        check=True,
    )
    return decoded, temp_dir


def _load_mono(path):
    """Loads a source as mono 44.1 kHz samples, resampling through ffmpeg if needed."""
    try:
        return _read_wav(path)
    except (ValueError, wave.Error):
        decoded, temp_dir = _decode_with_ffmpeg(path)
        try:
            return _read_wav(decoded)
        finally:
            shutil.rmtree(temp_dir, ignore_errors=True)


def _load_stereo(path):
    """Loads a source as stereo 44.1 kHz samples shaped (frames, 2) through ffmpeg."""
    decoded, temp_dir = _decode_with_ffmpeg(path, channels=2)
    try:
        with wave.open(decoded, "rb") as handle:
            if handle.getframerate() != RATE or handle.getnchannels() != 2:
                raise ValueError("Expected a stereo %d Hz decode" % RATE)
            raw = handle.readframes(handle.getnframes())
        return np.frombuffer(raw, dtype="<i2").astype(np.float64).reshape(-1, 2) / 32768.0
    finally:
        shutil.rmtree(temp_dir, ignore_errors=True)


def _write_wav(name, signal):
    """Stores mono float samples as 16-bit PCM."""
    path = os.path.join(OUT_DIR, name)
    data = np.clip(signal, -1.0, 1.0)
    with wave.open(path, "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes((data * 32767.0).astype("<i2").tobytes())
    print("WROTE %s  %.3fs" % (path, len(signal) / RATE))


def _write_ogg_stereo(name, signal, quality=5):
    """Stores a long stereo bed as Ogg Vorbis; the game streams it instead of holding PCM."""
    path = os.path.join(OUT_DIR, name)
    ffmpeg = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if ffmpeg is None:
        raise RuntimeError("ffmpeg is required to encode %s; set the FFMPEG variable" % path)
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


def _envelope(signal, window_s):
    """Returns the moving-average magnitude envelope."""
    window = max(1, int(RATE * window_s))
    return np.convolve(np.abs(signal), np.ones(window) / window, mode="same")


def _highpass(signal, cutoff_hz):
    """Second-order Butterworth high-pass; removes room rumble and handling noise."""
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
    for index in range(len(signal)):
        value = signal[index]
        result = b0 * value + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1 = x1, value
        y2, y1 = y1, result
        out[index] = result
    return out


def _fade_in(signal, seconds):
    """Fades the head in from zero so the sample starts without a click."""
    count = min(len(signal), int(RATE * seconds))
    if count <= 0:
        return signal
    ramp = np.linspace(0.0, 1.0, count)
    signal[:count] *= ramp
    return signal


def _fade_out(signal, seconds):
    """Fades the tail to zero to avoid a click at the cut."""
    count = min(len(signal), int(RATE * seconds))
    if count <= 0:
        return signal
    ramp = np.linspace(1.0, 0.0, count)
    signal[-count:] *= ramp
    return signal


def _normalize(signal, peak):
    top = float(np.max(np.abs(signal)))
    return signal / top * peak if top > 0.0 else signal


def _normalize_rms(signal, level_db, peak_limit):
    """Matches perceived loudness across takes while capping transient peaks."""
    rms = float(np.sqrt(np.mean(np.square(signal))))
    if rms <= 0.0:
        return signal
    scaled = signal * (10.0 ** (level_db / 20.0) / rms)
    top = float(np.max(np.abs(scaled)))
    return scaled * (peak_limit / top) if top > peak_limit else scaled


def _soft_limit(signal, ceiling):
    """Folds the samples above a soft knee into the ceiling without hard clipping."""
    knee = ceiling * 0.55
    magnitude = np.abs(signal)
    over = magnitude > knee
    if not np.any(over):
        return signal
    limited = magnitude.copy()
    limited[over] = knee + (ceiling - knee) * np.tanh(
        (magnitude[over] - knee) / (ceiling - knee))
    return np.sign(signal) * limited


def _resample(signal, speed):
    """Resamples by speed; above 1 shortens the take and raises its pitch."""
    count = int(len(signal) / speed)
    return np.interp(np.arange(count) * speed, np.arange(len(signal)), signal)


def _loudness_match(signal, level_db, ceiling):
    """Matches RMS loudness across takes while a soft limiter keeps their peaks in bounds."""
    for _ in range(4):
        rms = float(np.sqrt(np.mean(np.square(signal))))
        if rms <= 0.0:
            return signal
        signal = _soft_limit(signal * (10.0 ** (level_db / 20.0) / rms), ceiling)
    return signal


def _onsets(env, threshold):
    """Returns the first sample of every short event above the envelope threshold."""
    active = env > threshold
    edges = np.flatnonzero(np.diff(active.astype(np.int8)) == 1) + 1
    onsets = []
    last = -RATE
    for edge in edges:
        if edge - last > RATE * 0.25:
            onsets.append(int(edge))
            last = edge
    return onsets


def _tick_features(signal, onset, env):
    """Measures peak position, level, decay and spectral centroid of one clock event."""
    window = env[onset:onset + int(RATE * 0.15)]
    peak = onset + int(np.argmax(window))
    start = max(0, peak - int(RATE * 0.01))
    segment = signal[start:peak + int(RATE * 0.09)]
    spectrum = np.abs(np.fft.rfft(segment * np.hanning(len(segment))))
    freqs = np.fft.rfftfreq(len(segment), 1.0 / RATE)
    centroid = float((spectrum * freqs).sum() / max(spectrum.sum(), 1e-12))
    local = env[peak:peak + int(RATE * 0.5)]
    dropped = np.argmax(local < local.max() * 0.1)
    decay = dropped / RATE if local[dropped] < local.max() * 0.1 else 1.0
    return dict(peak=peak, level=float(env[peak]), centroid=centroid, decay=decay)


def clock_ticks():
    """Selects two distinct timbres and exports a short clean sample for each."""
    decoded, temp_dir = _decode_with_ffmpeg(CLOCK_SOURCE)
    try:
        signal = _read_wav(decoded)
    finally:
        shutil.rmtree(temp_dir, ignore_errors=True)
    env = _envelope(signal, 0.002)
    env_max = float(np.max(env))
    onsets = _onsets(env, env_max * 0.08)
    features = [_tick_features(signal, onset, env) for onset in onsets]
    loud = [f for f in features[:12] if f["level"] >= env_max * 0.75 and f["decay"] < 0.025]
    if len(loud) < 2:
        raise RuntimeError("Could not find two clean clock ticks")
    tick = max(loud, key=lambda f: f["centroid"])
    tock = min(loud, key=lambda f: f["centroid"])
    for name, feature in (("clock_tick.wav", tick), ("clock_tock.wav", tock)):
        start = max(0, feature["peak"] - int(RATE * 0.025))
        sample = signal[start:feature["peak"] + int(RATE * 0.14)].copy()
        sample = _highpass(sample, CLOCK_HIGHPASS_HZ)
        sample = _fade_in(_fade_out(sample, 0.05), 0.002)
        _write_wav(name, _normalize(sample, CLOCK_PEAK))
    print("  tick centroid %.0f Hz, tock centroid %.0f Hz" % (tick["centroid"], tock["centroid"]))


def _pull_runs(signal, threshold=0.12, min_length_s=0.4, merge_gap_s=0.25, window_s=0.03):
    """Merges the envelope into the separate pulls of the recording."""
    env = _envelope(signal, window_s)
    active = env > np.max(env) * threshold
    runs = []
    index = 0
    while index < len(signal):
        if not active[index]:
            index += 1
            continue
        end = index
        while end < len(signal) and active[end]:
            end += 1
        if (end - index) / RATE >= min_length_s:
            runs.append((index, end))
        index = end
    merged = []
    for start, end in runs:
        if merged and (start - merged[-1][1]) / RATE < merge_gap_s:
            merged[-1] = (merged[-1][0], end)
        else:
            merged.append((start, end))
    return merged


def _loop_wrap(signal, crossfade_s=ZIPPER_CROSSFADE_S):
    """Folds the audio past the loop end into its head so playback wraps without a seam."""
    fade = int(RATE * crossfade_s)
    anchor = len(signal) - fade
    span = int(RATE * ZIPPER_ZERO_SEARCH_S)
    crossing = anchor + int(np.argmin(np.abs(signal[anchor - span:anchor + span + 1]))) - span
    loop = signal[:crossing].copy()
    tail = signal[crossing:crossing + fade]
    phase = np.linspace(np.pi * 0.5, 0.0, len(tail))
    head = loop[:len(tail)].copy()
    loop[:len(tail)] = head * np.cos(phase) + tail * np.sin(phase)
    return loop


def _loop_take(signal, start, end):
    """Wraps a pull into a seamless loop by crossfading its head into its tail."""
    fade = int(RATE * ZIPPER_CROSSFADE_S)
    start += int(RATE * 0.05)
    end -= int(RATE * 0.03)
    length = min(end - start - fade, int(RATE * ZIPPER_TARGET_LENGTH_S))
    if length <= fade:
        raise RuntimeError("Zipper pull is too short to loop")
    # Start the loop on a zero crossing so the first play does not click.
    anchor = start + length
    span = int(RATE * ZIPPER_ZERO_SEARCH_S)
    crossing = anchor + int(np.argmin(np.abs(signal[anchor - span:anchor + span + 1]))) - span
    loop = signal[start:crossing].copy()
    tail = signal[crossing:crossing + fade]
    phase = np.linspace(np.pi * 0.5, 0.0, len(tail))
    head = loop[:len(tail)].copy()
    loop[:len(tail)] = head * np.cos(phase) + tail * np.sin(phase)
    return loop


def _join_strokes(strokes, level_db):
    """Level-matches short strokes and blends them into one continuous texture."""
    fade = int(RATE * ZIPPER_JOIN_CROSSFADE_S)
    joined = _normalize_rms(strokes[0], level_db, 0.9).copy()
    for stroke in strokes[1:]:
        part = _normalize_rms(stroke, level_db, 0.9)
        count = min(fade, len(part), len(joined))
        phase = np.linspace(0.0, np.pi * 0.5, count)
        head = joined[-count:].copy()
        joined = np.concatenate([
            joined[:-count],
            head * np.cos(phase) + part[:count] * np.sin(phase),
            part[count:],
        ])
    return joined


def zipper_loops():
    """Exports three varied seamless loops from the three longest pulls."""
    signal = _load_mono(ZIPPER_SOURCE)
    signal = _highpass(signal, ZIPPER_HIGHPASS_HZ)
    runs = sorted(_pull_runs(signal), key=lambda run: run[1] - run[0], reverse=True)[:3]
    if len(runs) < 3:
        raise RuntimeError("Expected at least three zipper pulls")
    for index, (start, end) in enumerate(sorted(runs), start=1):
        _write_wav("zipper_pull_%d.wav" % index,
                   _loudness_match(_loop_take(signal, start, end), ZIPPER_LEVEL_DB, ZIPPER_PEAK))


def zipper_variants():
    """Builds extra loop takes from the recordings that hold several short zip strokes."""
    soft = _highpass(_load_mono(ZIPPER_SOFT_SOURCE), ZIPPER_HIGHPASS_HZ)
    sharp = _highpass(_load_mono(ZIPPER_SHARP_SOURCE), ZIPPER_HIGHPASS_HZ)
    soft_runs = _pull_runs(soft, ZIPPER_STROKE_THRESHOLD, ZIPPER_STROKE_MIN_S,
                           ZIPPER_STROKE_GAP_S, 0.02)
    sharp_runs = _pull_runs(sharp, ZIPPER_STROKE_THRESHOLD, ZIPPER_STROKE_MIN_S,
                            ZIPPER_STROKE_GAP_S, 0.02)
    if len(soft_runs) < 4 or len(sharp_runs) < 2:
        raise RuntimeError("Expected four soft and two sharp zipper strokes")
    soft = [soft[start:end] for start, end in soft_runs]
    sharp = [sharp[start:end] for start, end in sharp_runs]
    takes = {
        "zipper_pull_4.wav": [soft[2], soft[3]],
        "zipper_pull_5.wav": [soft[3], soft[2]],
        "zipper_pull_6.wav": [soft[1], soft[0]],
        "zipper_pull_7.wav": [sharp[0], sharp[1]],
        "zipper_pull_8.wav": [sharp[1], sharp[0]],
    }
    for name, strokes in takes.items():
        joined = _join_strokes(strokes, ZIPPER_LEVEL_DB)
        loop = _loop_wrap(joined)
        _write_wav(name, _loudness_match(loop, ZIPPER_LEVEL_DB, ZIPPER_PEAK))


def zipper_extra():
    """Adds loop takes from the jacket and variety recordings to the drag pool."""
    takes = []
    for path in (ZIPPER_VARIETY_SOURCE, ZIPPER_JACKET_SOURCE):
        signal = _highpass(_load_mono(path), ZIPPER_HIGHPASS_HZ)
        runs = _pull_runs(signal, 0.04, 0.6, 0.12, 0.02)
        longest = sorted(runs, key=lambda run: run[1] - run[0], reverse=True)[:3]
        takes.extend((signal, run) for run in longest)
    if len(takes) < 5:
        raise RuntimeError("Expected five extra zipper pulls")
    for index, (signal, (start, end)) in enumerate(takes[:5], start=9):
        loop = _loop_take(signal, start, end)
        _write_wav("zipper_pull_%d.wav" % index,
                   _loudness_match(loop, ZIPPER_LEVEL_DB, ZIPPER_PEAK))


def _cut(signal, time_s, length_s, preroll_s, highpass_hz, peak, fade_out_s):
    """Copies one event with an even start, cleans it and normalizes the peak."""
    start = max(0, int((time_s - preroll_s) * RATE))
    sample = signal[start:start + int(length_s * RATE)].copy()
    sample = _highpass(sample, highpass_hz)
    sample = _fade_in(_fade_out(sample, fade_out_s), 0.0015)
    return _normalize(sample, peak)


def _step_sample(signal, onset, length_s=FOOTSTEP_LENGTH_S, level_db=FOOTSTEP_SOFT_LEVEL_DB):
    """Cuts one footstep with a tight attack and loudness-matched level."""
    start = max(0, onset - int(RATE * 0.002))
    sample = signal[start:start + int(length_s * RATE)].copy()
    sample = _highpass(sample, FOOTSTEP_HIGHPASS_HZ)
    sample = _fade_in(_fade_out(sample, 0.075), 0.002)
    return _loudness_match(sample, level_db, FOOTSTEP_PEAK)


def _footstep_onsets(signal):
    """Returns the attack of every footfall separated by at least a third of a second."""
    env = _envelope(signal, 0.01)
    found = _onsets(env, float(np.max(env)) * FOOTSTEP_THRESHOLD)
    picked = []
    for onset in found:
        if not picked or onset - picked[-1] > RATE * 0.3:
            picked.append(onset)
    return picked


def footsteps():
    """Splits the sneaker and metal recordings into level-matched walk and run steps."""
    soft = _load_mono(FOOTSTEP_SOFT_SOURCE)
    soft_steps = _footstep_onsets(soft)
    if len(soft_steps) < 2:
        raise RuntimeError("Expected two sneaker steps")
    for index, onset in enumerate(soft_steps[:2], start=1):
        _write_wav("footstep_soft_%d.wav" % index,
                   _step_sample(soft, onset, FOOTSTEP_LENGTH_S, FOOTSTEP_SOFT_LEVEL_DB))
        _write_wav("footstep_soft_run_%d.wav" % index,
                   _step_sample(soft, onset, FOOTSTEP_RUN_LENGTH_S, FOOTSTEP_SOFT_RUN_LEVEL_DB))
    metal = _load_mono(FOOTSTEP_METAL_SOURCE)
    metal_steps = [onset for onset in _footstep_onsets(metal) if onset > int(RATE * 0.05)]
    if len(metal_steps) < 6:
        raise RuntimeError("Expected six metal steps")
    loudest = sorted(
        metal_steps,
        key=lambda onset: np.abs(metal[onset:onset + int(RATE * 0.1)]).max(),
        reverse=True,
    )[:6]
    for index, onset in enumerate(sorted(loudest), start=1):
        _write_wav("footstep_metal_%d.wav" % index,
                   _step_sample(metal, onset, FOOTSTEP_LENGTH_S, FOOTSTEP_METAL_LEVEL_DB))
        _write_wav("footstep_metal_run_%d.wav" % index,
                   _step_sample(metal, onset, FOOTSTEP_RUN_LENGTH_S, FOOTSTEP_METAL_RUN_LEVEL_DB))


def lock_audio():
    """Cuts the dial detents, the latch snaps and the release clunks of the lock recording."""
    signal = _load_mono(LOCK_SOURCE)
    for index, time_s in enumerate(LOCK_DIAL_TIMES, start=1):
        _write_wav("lock_dial_%d.wav" % index,
                   _cut(signal, time_s, 0.12, 0.012, LOCK_DIAL_HIGHPASS_HZ,
                        LOCK_DIAL_PEAK, 0.02))
    for index, time_s in enumerate(LATCH_CLICK_TIMES, start=1):
        _write_wav("latch_click_%d.wav" % index,
                   _cut(signal, time_s, 0.16, 0.012, LOCK_DIAL_HIGHPASS_HZ,
                        LATCH_CLICK_PEAK, 0.04))
    for index, time_s in enumerate(LOCK_UNLOCK_TIMES, start=1):
        _write_wav("lock_unlock_%d.wav" % index,
                   _cut(signal, time_s, 0.55, 0.025, LOCK_UNLOCK_HIGHPASS_HZ,
                        LOCK_UNLOCK_PEAK, 0.16))


def door_audio():
    """Cuts the two hinge creaks and the two closing slams out of the door recording."""
    signal = _load_mono(DOOR_SOURCE)
    for index, (time_s, length_s) in enumerate(DOOR_HINGE_CUTS, start=1):
        _write_wav("door_hinge_%d.wav" % index,
                   _cut(signal, time_s, length_s, 0.01, DOOR_HINGE_HIGHPASS_HZ,
                        DOOR_HINGE_PEAK, 0.04))
    for index, (time_s, length_s) in enumerate(DOOR_CLOSE_CUTS, start=1):
        _write_wav("door_close_%d.wav" % index,
                   _cut(signal, time_s, length_s, 0.015, DOOR_CLOSE_HIGHPASS_HZ,
                        DOOR_CLOSE_PEAK, 0.14))


def bag_handle_audio():
    """Cuts the handle-release clicks out of the suitcase handle recording."""
    signal = _load_mono(BAG_HANDLE_SOURCE)
    for index, (time_s, length_s) in enumerate(BAG_OPEN_CUTS, start=1):
        _write_wav("bag_open_%d.wav" % index,
                   _cut(signal, time_s, length_s, 0.006, BAG_OPEN_HIGHPASS_HZ,
                        BAG_OPEN_PEAK, 0.07))


def cloth_audio():
    """Cuts camera-transition swishes and fabric rustles out of the jacket foley."""
    signal = _load_mono(CLOTH_SOURCE)
    for index, (start_s, end_s, fade_in_s, fade_out_s) in enumerate(CLOTH_SWISH_CUTS, start=1):
        sample = signal[int(start_s * RATE):int(end_s * RATE)].copy()
        sample = _highpass(sample, CLOTH_HIGHPASS_HZ)
        sample = _fade_in(_fade_out(sample, fade_out_s), fade_in_s)
        _write_wav("cloth_swish_%d.wav" % index,
                   _normalize_rms(sample, CLOTH_SWISH_LEVEL_DB, CLOTH_SWISH_PEAK))
    for index, (start_s, end_s, fade_in_s, fade_out_s) in enumerate(CLOTH_RUSTLE_CUTS, start=1):
        sample = signal[int(start_s * RATE):int(end_s * RATE)].copy()
        sample = _highpass(sample, CLOTH_HIGHPASS_HZ)
        sample = _fade_in(_fade_out(sample, fade_out_s), fade_in_s)
        _write_wav("cloth_rustle_%d.wav" % index,
                   _normalize_rms(sample, CLOTH_RUSTLE_LEVEL_DB, CLOTH_RUSTLE_PEAK))


def cardboard_audio():
    """Cuts the luggage set-down thuds and the thrown-bag strike pool."""
    drop = _load_mono(CARDBOARD_DROP_SOURCE)
    landing_s, length_s, fade_out_s = BAG_DROP_CUT
    _write_wav("bag_drop_1.wav",
               _cut(drop, landing_s, length_s, 0.016, BAG_DROP_HIGHPASS_HZ,
                    BAG_DROP_PEAK, fade_out_s))
    hits = _load_mono(CARDBOARD_HITS_SOURCE)
    for index, time_s in enumerate(BAG_DROP_KNOCK_TIMES, start=2):
        _write_wav("bag_drop_%d.wav" % index,
                   _cut(hits, time_s, BAG_DROP_KNOCK_LENGTH_S, 0.006,
                        BAG_DROP_HIGHPASS_HZ, BAG_DROP_PEAK, 0.16))
    for index, time_s in enumerate(BAG_HIT_TIMES, start=1):
        start = max(0, int((time_s - 0.006) * RATE))
        sample = hits[start:start + int(BAG_HIT_LENGTH_S * RATE)].copy()
        sample = _highpass(sample, BAG_HIT_HIGHPASS_HZ)
        sample = _fade_in(_fade_out(sample, 0.14), 0.0015)
        _write_wav("bag_hit_%d.wav" % index,
                   _normalize_rms(sample, BAG_HIT_LEVEL_DB, BAG_HIT_PEAK))


def _loop_wrap_stereo(signal, crossfade_s):
    """Folds the tail of a stereo bed into its head so the loop point is inaudible."""
    fade = int(RATE * crossfade_s)
    loop = signal[:-fade].copy()
    tail = signal[len(loop):]
    phase = np.linspace(np.pi * 0.5, 0.0, fade)[:, None]
    head = loop[:fade].copy()
    loop[:fade] = head * np.cos(phase) + tail * np.sin(phase)
    return loop


def ambience_loop():
    """Wraps the garden recording into the seamless stereo outdoor bed."""
    signal = _load_stereo(AMBIENCE_SOURCE)
    loop = _loop_wrap_stereo(signal, AMBIENCE_CROSSFADE_S)
    _write_ogg_stereo("outdoor_ambience.ogg",
                      _normalize_rms(loop, AMBIENCE_LEVEL_DB, AMBIENCE_PEAK))


def crane_motor_loop():
    """Wraps the steady chain-motor stretch into the seamless winch loop."""
    start_s, end_s = CRANE_MOTOR_CUT
    signal = _load_mono(CRANE_MOTOR_SOURCE)[int(start_s * RATE):int(end_s * RATE)]
    signal = _highpass(signal, CRANE_MOTOR_HIGHPASS_HZ)
    loop = _loop_wrap(signal, CRANE_MOTOR_CROSSFADE_S)
    # The chain clanks tower over the hum; limiting them lets the bed sit at an audible level.
    motor = _normalize(loop, CRANE_MOTOR_PEAK)
    for _ in range(MECHANISM_LIMIT_PASSES):
        motor = _normalize(_soft_limit(motor, MECHANISM_LIMIT_CEILING), CRANE_MOTOR_PEAK)
    _write_wav("crane_motor_loop.wav",
               _normalize_rms(motor, CRANE_MOTOR_LEVEL_DB, CRANE_MOTOR_PEAK))


def hatch_slide():
    """Speeds the chain motor up into the 2.25 s slide of the hatch leaves."""
    start_s, end_s = HATCH_SLIDE_CUT
    signal = _load_mono(CRANE_MOTOR_SOURCE)[int(start_s * RATE):int(end_s * RATE)]
    signal = _highpass(signal, HATCH_SLIDE_HIGHPASS_HZ)
    signal = _resample(signal, HATCH_SLIDE_SPEED)
    signal = _fade_in(_fade_out(signal, HATCH_SLIDE_FADE_OUT_S), HATCH_SLIDE_FADE_IN_S)
    _write_wav("hatch_slide.wav",
               _loudness_match(signal, HATCH_SLIDE_LEVEL_DB, HATCH_SLIDE_PEAK))


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    clock_ticks()
    zipper_loops()
    zipper_variants()
    zipper_extra()
    footsteps()
    lock_audio()
    door_audio()
    bag_handle_audio()
    cloth_audio()
    cardboard_audio()
    ambience_loop()
    crane_motor_loop()
    hatch_slide()
