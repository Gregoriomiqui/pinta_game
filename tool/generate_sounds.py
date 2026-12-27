"""Genera los efectos de sonido de assets/audio/ (sintetizados, sin samples).

Uso: python3 tool/generate_sounds.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"


def envelope(i, n, attack=0.01):
    t = i / RATE
    a = min(1.0, t / attack) if attack > 0 else 1.0
    return a * (1 - i / n) ** 2


def sweep(f0, f1, dur, wave_fn=math.sin, vol=0.5):
    n = int(RATE * dur)
    out, phase = [], 0.0
    for i in range(n):
        f = f0 + (f1 - f0) * i / n
        phase += 2 * math.pi * f / RATE
        out.append(vol * wave_fn(phase) * envelope(i, n))
    return out


def square(p):
    return 1.0 if math.sin(p) >= 0 else -1.0


def noise(dur, vol=0.4, seed=1):
    rng = random.Random(seed)
    n = int(RATE * dur)
    out, last = [], 0.0
    for i in range(n):
        last = last * 0.6 + rng.uniform(-1, 1) * 0.4  # ruido filtrado
        out.append(vol * last * envelope(i, n, attack=0.002))
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]


def concat(*tracks):
    return [s for t in tracks for s in t]


def save(name, samples):
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(
            b"".join(
                struct.pack("<h", int(max(-1, min(1, s)) * 32767 * 0.9))
                for s in samples
            )
        )


save("jump.wav", sweep(320, 720, 0.14, vol=0.45))
save("dive.wav", mix(noise(0.18, 0.5, seed=2), sweep(500, 180, 0.18, vol=0.25)))
save("tag.wav", concat(sweep(880, 880, 0.06, square, 0.3),
                       sweep(660, 440, 0.14, square, 0.3)))
save("pass.wav", mix(noise(0.1, 0.35, seed=3), sweep(900, 1400, 0.1, vol=0.3)))
save("pickup.wav", concat(sweep(660, 660, 0.06, vol=0.4),
                          sweep(990, 990, 0.06, vol=0.4),
                          sweep(1320, 1320, 0.12, vol=0.4)))
save("boli.wav", mix(sweep(523, 523, 0.3, vol=0.3), sweep(784, 784, 0.3, vol=0.2)))
