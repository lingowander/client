#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Write the cafe advance blip.

The clip is two decaying sines. Nothing is sampled, downloaded, or synthesized
by a model. The wave module in the Python standard library writes the file.
"""

import hashlib
import math
import struct
import wave
from pathlib import Path

RATE = 22050
SECONDS = 0.46


def _sample(t: float) -> float:
    first = 0.0
    if t < 0.30:
        first = math.exp(-t / 0.09) * math.sin(2 * math.pi * 880.0 * t)
    second = 0.0
    later = t - 0.16
    if later > 0.0:
        second = math.exp(-later / 0.11) * math.sin(2 * math.pi * 1318.5 * later)
    fade = min(1.0, t / 0.008)
    tail = SECONDS - t
    if tail < 0.02:
        fade *= max(0.0, tail / 0.02)
    return max(-1.0, min(1.0, 0.42 * fade * (first + 0.72 * second)))


def main() -> None:
    count = int(RATE * SECONDS)
    frames = bytearray()
    for index in range(count):
        value = int(_sample(index / RATE) * 32767)
        frames += struct.pack("<h", value)
    root = Path(__file__).resolve().parents[1]
    out = root / "assets" / "audio" / "cafe_advance.wav"
    out.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(out), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(frames)
    digest = hashlib.sha256(out.read_bytes()).hexdigest()
    print(f"{out} bytes={out.stat().st_size} sha256={digest}")


if __name__ == "__main__":
    main()
