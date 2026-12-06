#!/usr/bin/env python3
"""Generates Rotapet's chiptune sound effects (original, no third-party assets).

Writes 16-bit mono WAVs to android/app/src/main/res/raw/sfx_*.wav, which Sfx.kt loads
into a SoundPool. Standard library only; deterministic (fixed noise seed).

    python3 tools/make_sounds.py
"""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "android/app/src/main/res/raw"
VOLUME = 0.35

_noise = random.Random(1996)

# note name -> Hz (A4 = 440)
_SEMI = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}


def hz(note: str) -> float:
    """'C5', 'F#4', 'Bb3' -> frequency."""
    name, rest = note[0], note[1:]
    shift = 0
    if rest[0] in "#b":
        shift = 1 if rest[0] == "#" else -1
        rest = rest[1:]
    return 440.0 * 2 ** ((_SEMI[name] + shift + (int(rest) - 4) * 12) / 12)


def square(f0, ms, f1=None, duty=0.5, decay=True):
    """Square wave (optionally sliding f0 -> f1) with a short attack and linear decay."""
    n = int(RATE * ms / 1000)
    f1 = f1 or f0
    out, phase = [], 0.0
    for i in range(n):
        t = i / n
        phase = (phase + (f0 + (f1 - f0) * t) / RATE) % 1.0
        env = min(1.0, i / 40) * ((1.0 - t) if decay else 1.0)
        out.append((1.0 if phase < duty else -1.0) * env)
    return out


def noise(ms, decay=True, step=1):
    """White noise; larger step = lower, crunchier noise."""
    n = int(RATE * ms / 1000)
    out, v = [], 0.0
    for i in range(n):
        if i % step == 0:
            v = _noise.uniform(-1, 1)
        out.append(v * ((1.0 - i / n) if decay else 1.0))
    return out


def rest(ms):
    return [0.0] * int(RATE * ms / 1000)


def notes(seq, ms, duty=0.5, gap=0):
    out = []
    for n in seq:
        out += square(hz(n), ms, duty=duty) + rest(gap)
    return out


SOUNDS = {
    # UI
    "move": square(hz("A5"), 28, duty=0.25),
    "ok": notes(["E5", "B5"], 45),
    "back": notes(["B5", "E5"], 45),
    "hop": square(hz("E5"), 90, f1=hz("E6"), duty=0.25),
    "refuse": square(150, 110, f1=120, duty=0.25, decay=False) + rest(30) + square(120, 120, duty=0.25),
    # care
    "eat": notes(["C5", "G4", "C5", "G4"], 45, duty=0.25, gap=15),
    "clean": noise(260, step=2),
    "medicine": notes(["C5", "E5", "G5", "C6"], 50, duty=0.25),
    "lights": square(hz("C5"), 70, f1=hz("C4"), duty=0.25),
    "scold": square(hz("D4"), 90, duty=0.5) + square(hz("D4"), 90, duty=0.25),
    # minigame
    "good": notes(["G5", "C6"], 60),
    "bad": square(hz("G4"), 200, f1=hz("C4"), duty=0.25),
    "win": notes(["C5", "E5", "G5", "C6"], 80) + square(hz("C6"), 220, duty=0.25),
    "lose": notes(["G4", "E4"], 140, duty=0.25) + square(hz("C4"), 320, duty=0.25),
    # RG Rotate screen swivel (played by Kotlin on the hinge keys F12 / F9)
    "spin": square(hz("C4"), 260, f1=hz("C6"), duty=0.25, decay=False)
    + square(hz("C6"), 220, f1=hz("G5"), duty=0.25),
    "land": noise(50, step=6) + rest(20) + notes(["G5", "C6"], 55, duty=0.5),
    # pet events (played by Kotlin when the simulation changes)
    "call": square(hz("A6"), 70, duty=0.5, decay=False) + rest(60) + square(hz("A6"), 70, duty=0.5, decay=False),
    "hatch": noise(90, step=4) + rest(40) + noise(70, step=4) + rest(60) + notes(["C5", "E5", "G5"], 70),
    "evolve": square(220, 650, f1=1320, duty=0.25, decay=False) + notes(["C6", "G6", "C7"], 70),
    "sick": (square(hz("E4"), 120, duty=0.25) + square(hz("Eb4"), 120, duty=0.25)) * 2,
    "death": notes(["G4", "Eb4", "C4"], 260, duty=0.5, gap=40) + square(hz("C3"), 700, duty=0.5),
    # runs (played by Flutter; keep them last: noise() shares one seeded generator)
    "jump": square(hz("C5"), 80, f1=hz("C6"), duty=0.5),
    "puff": square(hz("G4"), 60, f1=hz("D5"), duty=0.125) + noise(40, step=3),
    "shot": noise(90, step=2) + square(hz("A5"), 50, f1=hz("A4"), duty=0.25),
    "hit": square(hz("E4"), 70, f1=hz("Bb3"), duty=0.5) + noise(80, step=8),
    "pickup": notes(["E6", "B6"], 40, duty=0.25),
    "defeat": noise(60, step=5) + notes(["C6", "G6"], 40, duty=0.25),
    "clear": notes(["C5", "E5", "G5", "C6", "E6", "G6"], 65, duty=0.5) + square(hz("C7"), 260, duty=0.25),
    "fail": notes(["E5", "C5", "A4"], 110, duty=0.25) + square(hz("F4"), 300, f1=hz("C4"), duty=0.25),
}


def write(name, samples):
    peak = max(1e-9, max(abs(s) for s in samples))
    gain = VOLUME / peak
    frames = b"".join(struct.pack("<h", int(max(-1, min(1, s * gain)) * 32767)) for s in samples)
    path = OUT / f"sfx_{name}.wav"
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(frames)
    return path


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, samples in SOUNDS.items():
        p = write(name, samples)
        print(f"{p.name:22} {len(samples) / RATE * 1000:5.0f} ms")
