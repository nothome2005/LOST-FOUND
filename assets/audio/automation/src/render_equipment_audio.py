"""Render the three original cassettes and short machinery cues."""

from array import array
import math
from pathlib import Path
import random
import wave

RATE = 24000
DIRECTORY = Path(__file__).resolve().parent.parent
rng = random.Random(412)


def write_wave(name, samples):
    pcm = array("h", (int(max(-1.0, min(1.0, x)) * 30000) for x in samples))
    with wave.open(str(DIRECTORY / f"{name}.wav"), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        out.writeframes(pcm.tobytes())


def cue(name, duration, sound):
    write_wave(name, (sound(i / RATE) for i in range(int(duration * RATE))))


def tape(name, tempo, mode, progression, melody):
    beat = 60 / tempo
    length = beat * 32
    samples = [0.0] * int(length * RATE)

    def add(start, duration, render):
        origin = int(start * RATE)
        for index in range(int(duration * RATE)):
            time = index / RATE
            samples[(origin + index) % len(samples)] += render(time)

    def note(start, duration, pitch, volume, voice):
        frequency = 440 * 2 ** ((pitch - 69) / 12)

        def tone(time):
            envelope = min(time / 0.023, 1.0) * min((duration - time) / 0.07, 1.0)
            phase = math.tau * frequency * time
            if voice == "pad":
                body = (math.sin(phase) + .26 * math.sin(phase * 2.004)) * .77
            elif voice == "bass":
                body = math.sin(phase) * .76 + math.sin(phase * 2) * .24
            else:
                body = math.exp(-4.0 * time) * (math.sin(phase) + .23 * math.sin(phase * 3))
            return volume * envelope * body

        add(start, duration, tone)

    for bar in range(8):
        root, chord = progression[bar % len(progression)]
        offset = bar * 4 * beat
        chord_beats = (0.0, 1.65, 2.65) if mode == "jazz" else (0.0,)
        for pulse in chord_beats:
            for interval in chord:
                note(offset + pulse * beat, beat * (0.8 if mode == "jazz" else 4.1),
                     root + 12 + interval, .075, "keys" if mode == "jazz" else "pad")
        for pulse in range(4):
            bass = (0, 7, chord[1], 10)[pulse] if mode == "jazz" else (0, 0, 7, 0)[pulse]
            note(offset + pulse * beat, .69 * beat, root + bass, .18, "bass")
            at = offset + pulse * beat
            if pulse % 2 == 0 or mode == "synth":
                add(at, .18, lambda t: .22 * math.exp(-23 * t) * math.sin(math.tau * (72 * t - 84 * t * t)))
            if pulse % 2:
                add(at, .14, lambda t: rng.uniform(-.12, .12) * math.exp(-31 * t))
            add(at + (0.67 if mode == "jazz" else 0.5) * beat, .09,
                lambda t: rng.uniform(-.07, .07) * math.exp(-65 * t))
        for pulse, interval in melody[bar % len(melody)]:
            note(offset + pulse * beat, beat * .7, root + 24 + interval, .15, "keys")
            if mode == "synth":
                note(offset + (pulse + .375) * beat, beat * .65, root + 24 + interval, .04, "keys")
    write_wave(name, samples)


if __name__ == "__main__":
    tape("cassette_01", 81, "lofi", [(41, (0, 3, 7, 10)), (46, (0, 4, 7, 11)),
                                    (48, (0, 3, 7, 10)), (43, (0, 3, 7, 10))],
         [[(.25, 7), (1.5, 10), (2.5, 3)], [(.5, 11), (2, 7), (3.25, 4)]])
    tape("cassette_02_jazz", 112, "jazz", [(38, (0, 3, 7, 10)), (43, (0, 4, 7, 10)),
                                          (36, (0, 4, 7, 11)), (45, (0, 3, 7, 10))],
         [[(.65, 7), (1.65, 10), (2, 12), (3.65, 10)], [(0, 4), (1.65, 7), (2.65, 3)]])
    tape("cassette_03_synthwave", 104, "synth", [(45, (0, 3, 7, 12)), (41, (0, 4, 7, 12)),
                                               (48, (0, 4, 7, 12)), (43, (0, 4, 7, 12))],
         [[(.5, 12), (1.25, 7), (2.5, 10), (3.25, 7)], [(0, 12), (1.5, 7), (2.5, 4), (3.5, 7)]])
    cue("vacuum_intake", .76, lambda t: math.sin(math.pi * t / .76) ** 2 * (
        rng.uniform(-.30, .30) + .26 * math.sin(math.tau * (85 * t + 105 * t * t))))
    cue("pneumatic_cycle", .48, lambda t: rng.uniform(-.43, .43) * math.exp(-12 * t) +
        .52 * math.sin(math.tau * 88 * t) * math.exp(-35 * max(0.0, t - .12)) * float(t > .12))
    cue("scanner_clear", .21, lambda t: .34 * math.sin(math.tau * 842 * t) * math.sin(math.pi * t / .21))
    cue("scanner_hold", .31, lambda t: .44 * math.sin(math.tau * 312 * t) * math.sin(math.pi * t / .31))
    cue("quality_alarm", 1.45, lambda t: .39 * math.sin(math.tau * (
        704 * t - 58 * math.cos(7 * t))) * math.sin(math.pi * t / 1.45))
