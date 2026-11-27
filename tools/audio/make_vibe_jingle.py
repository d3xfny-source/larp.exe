#!/usr/bin/env python3
"""Jingle del grafiti secreto de Claude Code (logro "Vibe Coding Larp").

Arpegio corto Do-Mi-Sol-Do-Mi en onda cuadrada y triangular, con eco.
Uso: python3 tools/audio/make_vibe_jingle.py  → assets/sounds/vibe_jingle.wav
"""
import math
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "assets" / "sounds" / "vibe_jingle.wav"
SR = 44100
NOTES = [523.25, 659.25, 783.99, 1046.5, 1318.5]
NOTE_LEN = 0.09


def main() -> None:
    samples: list[float] = []
    for i, f in enumerate(NOTES):
        last = i == len(NOTES) - 1
        for k in range(int(SR * (0.45 if last else NOTE_LEN))):
            t = k / SR
            env = min(1.0, t * 200) * math.exp(-t * (6 if last else 14))
            square = 1.0 if math.sin(2 * math.pi * f * t) > 0 else -1.0
            tri = 2 / math.pi * math.asin(math.sin(2 * math.pi * f * 2 * t))
            samples.append((0.55 * square + 0.45 * tri) * env * 0.32)
    echo = int(SR * 0.12)
    out = samples + [0.0] * echo * 3
    for delay, gain in ((echo, 0.35), (echo * 2, 0.15)):
        for k, s in enumerate(samples):
            out[k + delay] += s * gain
    with wave.open(str(OUT), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, x)) * 32767)) for x in out))
    print("Guardado", OUT)


if __name__ == "__main__":
    main()
