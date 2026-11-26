#!/usr/bin/env python3
"""Genera los sonidos del prototipo de LARP.EXE (todos originales, sin assets de terceros).

Uso (desde la carpeta del proyecto):
    python3 tools/audio/generate_sounds.py

Crea archivos .wav mono de 16 bits a 22050 Hz en assets/sounds/. Son sonidos
"de época" hechos con ruido, golpes graves y filtros simples. Se pueden
reemplazar por sonidos de un pack cuando haya uno elegido (anotándolo en
docs/CREDITOS.md). La semilla es fija, así que siempre salen iguales.
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sounds")
rng = random.Random(1410)


# --- Utilidades ------------------------------------------------------------

def silence(seconds):
    return [0.0] * int(RATE * seconds)


def noise(seconds):
    return [rng.uniform(-1.0, 1.0) for _ in range(int(RATE * seconds))]


def sine(freq_start, freq_end, seconds, shape="sine"):
    n = int(RATE * seconds)
    out, phase = [], 0.0
    for i in range(n):
        f = freq_start + (freq_end - freq_start) * (i / max(n - 1, 1))
        phase += 2 * math.pi * f / RATE
        if shape == "square":
            out.append(1.0 if math.sin(phase) >= 0 else -1.0)
        elif shape == "tri":
            out.append(2 / math.pi * math.asin(math.sin(phase)))
        else:
            out.append(math.sin(phase))
    return out


def env(samples, attack, decay_power=1.0, hold=0.0):
    """Ataque lineal y caída exponencial-ish hasta 0 al final."""
    n = len(samples)
    a = max(int(RATE * attack), 1)
    h = int(RATE * hold)
    out = []
    for i, s in enumerate(samples):
        if i < a:
            g = i / a
        elif i < a + h:
            g = 1.0
        else:
            t = (i - a - h) / max(n - a - h, 1)
            g = (1.0 - t) ** decay_power
        out.append(s * g)
    return out


def lowpass(samples, cutoff):
    rc = 1.0 / (2 * math.pi * cutoff)
    alpha = (1.0 / RATE) / (rc + 1.0 / RATE)
    out, y = [], 0.0
    for s in samples:
        y += alpha * (s - y)
        out.append(y)
    return out


def highpass(samples, cutoff):
    rc = 1.0 / (2 * math.pi * cutoff)
    alpha = rc / (rc + 1.0 / RATE)
    out, prev_x, y = [], 0.0, 0.0
    for s in samples:
        y = alpha * (y + s - prev_x)
        prev_x = s
        out.append(y)
    return out


def mix(*tracks):
    n = max(len(t) for t, _ in tracks)
    out = [0.0] * n
    for t, gain in tracks:
        for i, s in enumerate(t):
            out[i] += s * gain
    return out


def delay(samples, seconds, feedback, mix_gain):
    d = int(RATE * seconds)
    out = samples + [0.0] * d * 4
    for i in range(d, len(out)):
        out[i] += out[i - d] * feedback * mix_gain
    return out


def crush(samples, bits=8, keep_every=2):
    """Baja la calidad a propósito: menos bits y menos frecuencia (sonido de época)."""
    levels = 2 ** (bits - 1)
    out, held = [], 0.0
    for i, s in enumerate(samples):
        if i % keep_every == 0:
            held = round(s * levels) / levels
        out.append(held)
    return out


def normalize(samples, peak=0.9):
    m = max(abs(s) for s in samples) or 1.0
    return [s * peak / m for s in samples]


# Sonidos que ya se reemplazaron por grabaciones de terceros (ver docs/CREDITOS.md).
# El script no los vuelve a escribir para no pisarlas.
REPLACED = {
    "shot_pistol", "shot_heavy_pistol", "shot_smg", "shot_rifle", "shot_rifle_light", "shot_shotgun",
    "land", "go", "win", "reload", "pump",
    # Subir de nivel: Postive Sounds de remaxim (CC-BY-SA 3.0), desde 0.1.20.
    "level_up",
    # Ya no se usan: el daño y la muerte son hurt_1..6 y death_1..2 (Michel Baradari).
    "hurt", "death",
}


def save(name, samples, peak=0.9):
    if name in REPLACED:
        return
    samples = normalize(samples, peak)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in samples))
    print("  ", os.path.relpath(path))


# --- Sonidos ---------------------------------------------------------------

def gunshot(length, body_freq, crack_cut, tail, bits=8, punch=1.0):
    crack = env(highpass(noise(0.04), crack_cut), 0.0005, 2.0)
    body = env(lowpass(noise(length), 1800), 0.001, 2.5)
    thump = env(sine(body_freq, body_freq * 0.4, 0.18), 0.001, 3.0)
    shot = mix((crack, 0.8), (body, 1.0), (thump, punch))
    shot = delay(shot, tail, 0.35, 1.0)
    return crush(shot, bits, 2)


def mechanical(clicks, spacing, pitch=1.0):
    out = []
    for i in range(clicks):
        c = env(highpass(noise(0.025), 2500 * pitch), 0.0005, 3.0)
        k = env(sine(900 * pitch, 500 * pitch, 0.03, "square"), 0.0005, 4.0)
        out += mix((c, 0.7), (k, 0.25)) + silence(spacing)
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    print("Generando sonidos en", os.path.relpath(OUT))

    # Disparos.
    save("shot_pistol", gunshot(0.22, 160, 3000, 0.05))
    save("shot_heavy_pistol", gunshot(0.28, 120, 2500, 0.06, punch=1.3))
    save("shot_smg", gunshot(0.14, 200, 3500, 0.03, bits=7))
    save("shot_rifle", gunshot(0.32, 110, 2200, 0.07, punch=1.2))
    save("shot_rifle_light", gunshot(0.26, 140, 2800, 0.06))
    save("shot_shotgun", gunshot(0.45, 80, 1500, 0.09, bits=7, punch=1.6))
    save("dry_fire", mechanical(1, 0.02, 1.4), 0.5)
    save("reload", silence(0.05) + mechanical(1, 0.35, 0.8) + mechanical(2, 0.08, 1.1), 0.6)
    save("pump", mechanical(1, 0.12, 0.7) + mechanical(1, 0.05, 0.9), 0.7)
    save("draw", mechanical(1, 0.02, 1.2), 0.4)

    # Cuchillo.
    swish = env(lowpass(highpass(noise(0.22), 700), 4000), 0.06, 1.5)
    save("knife_swing", crush(swish, 8, 2), 0.6)
    stab = mix((env(lowpass(noise(0.12), 900), 0.002, 2.0), 1.0), (env(sine(140, 70, 0.1), 0.001, 2.0), 0.8))
    save("knife_hit", crush(stab, 8, 2), 0.8)

    # Impactos.
    for i, cut in enumerate([3500, 4200, 3000]):
        tick = env(highpass(noise(0.05), cut), 0.0005, 3.0)
        ric = env(sine(2400 + i * 300, 1200 + i * 200, 0.12, "tri"), 0.002, 2.0) if i == 1 else silence(0.01)
        save("impact_concrete_%d" % (i + 1), crush(mix((tick, 1.0), (ric, 0.25)), 8, 2), 0.55)
    flesh = mix((env(lowpass(noise(0.09), 700), 0.001, 2.0), 1.0), (env(sine(110, 60, 0.08), 0.001, 2.0), 0.7))
    save("impact_flesh", crush(flesh, 8, 2), 0.7)

    # Jugador.
    for i in range(4):
        step = mix((env(lowpass(noise(0.07), 500 + i * 120), 0.002, 2.5), 1.0),
                   (env(sine(90 + i * 8, 60, 0.05), 0.001, 3.0), 0.5))
        save("step_%d" % (i + 1), crush(step, 8, 2), 0.35)
    save("land", crush(mix((env(lowpass(noise(0.14), 400), 0.002, 2.0), 1.0), (env(sine(80, 45, 0.12), 0.001, 2.0), 0.9)), 8, 2), 0.6)
    save("hurt", crush(mix((env(sine(320, 180, 0.22, "square"), 0.005, 1.5), 0.4), (env(lowpass(noise(0.2), 1200), 0.005, 2.0), 0.6)), 7, 2), 0.6)
    save("death", crush(mix((env(sine(260, 70, 0.7, "square"), 0.01, 1.2), 0.4), (env(lowpass(noise(0.6), 900), 0.01, 1.5), 0.5)), 7, 2), 0.7)

    # Interfaz.
    save("hitmarker", env(sine(1800, 1800, 0.05, "square"), 0.001, 2.0), 0.3)
    save("kill", env(sine(1320, 1320, 0.09, "tri") + sine(1760, 1760, 0.16, "tri"), 0.002, 1.2), 0.5)
    save("level_up", env(sine(660, 660, 0.08, "square") + sine(880, 880, 0.08, "square") + sine(1320, 1320, 0.2, "square"), 0.002, 1.0), 0.35)
    save("level_down", env(sine(660, 660, 0.1, "square") + sine(440, 440, 0.25, "square"), 0.002, 1.0), 0.35)
    save("countdown", env(sine(880, 880, 0.12, "square"), 0.002, 1.5), 0.35)
    save("go", env(sine(1320, 1320, 0.35, "square"), 0.002, 1.2), 0.4)
    save("win", env(sine(523, 523, 0.12, "square") + sine(659, 659, 0.12, "square") + sine(784, 784, 0.12, "square") + sine(1047, 1047, 0.45, "square"), 0.002, 0.8), 0.4)
    save("ui_click", env(sine(1000, 700, 0.03, "square"), 0.001, 3.0), 0.3)


if __name__ == "__main__":
    main()
