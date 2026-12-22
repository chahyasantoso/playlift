"""Makes the plate's two soft clicks and the rest's tick, from nothing but sine waves and a little noise.

    python3 tool/sound/click.py

writes assets/sounds/plate_up.wav (Play: a light, rising tick as the plate spins up) and
assets/sounds/plate_down.wav (Done: a lower, softer tock as it settles) and
assets/sounds/rest_tick.wav (a rest's last three seconds: a short, quiet tick). 44.1 kHz, 16-bit mono.
"""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "assets" / "sounds"


def click(path, *, tone, glide, thump, ms, level):
    random.seed(7)
    n = int(RATE * ms / 1000)
    frames = bytearray()
    phase = 0.0
    for i in range(n):
        t = i / RATE
        u = i / n
        # The tick: a short tone that glides, gone in a few ms.
        freq = tone * (1 + glide * u)
        phase += 2 * math.pi * freq / RATE
        tick = math.sin(phase) * math.exp(-t * 260)
        # The body: a low thump under it, a little longer.
        body = math.sin(2 * math.pi * thump * t) * math.exp(-t * 90) * 0.7
        # A breath of noise at the very start, for the edge of the click.
        grit = (random.random() * 2 - 1) * math.exp(-t * 900) * 0.25
        fade_in = min(1.0, i / (RATE * 0.0008))
        sample = (tick + body + grit) * level * fade_in
        frames += struct.pack("<h", int(max(-1, min(1, sample)) * 32767))
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(bytes(frames))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    click(OUT / "plate_up.wav", tone=2400, glide=0.35, thump=190, ms=60, level=0.45)
    click(OUT / "plate_down.wav", tone=1500, glide=-0.25, thump=120, ms=80, level=0.4)
    click(OUT / "rest_tick.wav", tone=1900, glide=0, thump=240, ms=40, level=0.3)
