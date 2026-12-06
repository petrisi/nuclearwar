#!/usr/bin/env python3
"""Procedural retro SFX + music synthesizer (stdlib only).
Amiga Paula-inspired: 8-bit mono PCM at 22050 Hz, written as WAV into assets/sfx
and assets/music. All sounds are our own synthesis (no original samples).
Run: python3 tools/make_sfx.py
"""
import math
import os
import random
import struct
import wave

SR = 22050
ROOT = os.path.join(os.path.dirname(__file__), "..", "assets")
random.seed(1989)


def write_wav(path, samples):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    # 8-bit unsigned PCM: crunchy Paula-style quantization
    data = bytes(max(0, min(255, int(128 + 127 * max(-1.0, min(1.0, s))))) for s in samples)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(1)
        w.setframerate(SR)
        w.writeframes(data)
    print("saved", os.path.relpath(path, ROOT), "%.2fs" % (len(samples) / SR))


def env(i, n, a=0.01, d=0.2):
    t = i / SR
    dur = n / SR
    if t < a:
        return t / a
    return max(0.0, 1.0 - (t - a) / max(1e-6, dur - a)) ** d


def silence(n):
    return [0.0] * int(n * SR)


def mix(*layers):
    n = max(len(l) for l in layers)
    out = [0.0] * n
    for l in layers:
        for i, v in enumerate(l):
            out[i] += v
    return out


def tone(freq, dur, kind="square", vol=0.5, glide=None, vibrato=0.0):
    n = int(dur * SR)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = freq if glide is None else freq + (glide - freq) * (t / dur)
        if vibrato:
            f *= 1.0 + vibrato * math.sin(2 * math.pi * 7 * t)
        ph += 2 * math.pi * f / SR
        if kind == "square":
            v = 1.0 if math.sin(ph) >= 0 else -1.0
        elif kind == "tri":
            v = 2 / math.pi * math.asin(math.sin(ph))
        elif kind == "saw":
            v = 2 * ((ph / (2 * math.pi)) % 1.0) - 1
        else:
            v = math.sin(ph)
        out.append(v * vol * env(i, n))
    return out


def noise(dur, vol=0.5, lp=1.0, decay=2.0):
    n = int(dur * SR)
    out = []
    last = 0.0
    for i in range(n):
        w = random.uniform(-1, 1)
        last = last + lp * (w - last)
        out.append(last * vol * max(0.0, 1 - i / n) ** decay)
    return out


def sfx(name, samples):
    write_wav(os.path.join(ROOT, "sfx", name + ".wav"), samples)


# --- UI ---
sfx("click", tone(1200, 0.04, "square", 0.35))
sfx("confirm", mix(tone(660, 0.07, "square", 0.35), tone(990, 0.10, "square", 0.3)[int(0.05 * SR):]))
sfx("cancel", tone(300, 0.12, "square", 0.35, glide=150))
sfx("beep", tone(880, 0.05, "square", 0.25))

# --- production / military ---
sfx("build", mix(noise(0.18, 0.5, 0.3, 3), tone(180, 0.15, "square", 0.3, glide=90)))
sfx("build_fail", tone(220, 0.25, "saw", 0.35, glide=70))
sfx("ready", mix(tone(500, 0.06, "square", 0.3), tone(700, 0.06, "square", 0.3)[int(0.07 * SR):],
                 tone(950, 0.09, "square", 0.3)[int(0.14 * SR):]))
sfx("load", mix(noise(0.12, 0.35, 0.5, 2), tone(320, 0.14, "tri", 0.4, glide=520)))
sfx("launch", mix(noise(0.9, 0.6, 0.35, 1.2), tone(140, 0.9, "saw", 0.35, glide=900)))
sfx("explosion", mix(noise(0.7, 0.9, 0.25, 1.6), tone(70, 0.6, "sine", 0.7, glide=35)))
sfx("explosion_big", mix(noise(1.4, 1.0, 0.15, 1.3), tone(55, 1.2, "sine", 0.9, glide=25),
                         noise(0.5, 0.5, 0.6, 2.0)))
sfx("intercept", mix(tone(1800, 0.10, "square", 0.4, glide=300), noise(0.15, 0.4, 0.8, 3)))
sfx("defense", mix(tone(400, 0.1, "square", 0.35, glide=800), tone(800, 0.12, "square", 0.3)[int(0.1 * SR):]))

# --- propaganda / diplomacy ---
sfx("propaganda", mix(tone(523, 0.09, "square", 0.3), tone(659, 0.09, "square", 0.3)[int(0.09 * SR):],
                      tone(784, 0.14, "square", 0.3)[int(0.18 * SR):]))
sfx("backfire", tone(600, 0.4, "saw", 0.4, glide=90))
sfx("fizzle", noise(0.25, 0.3, 0.7, 2.5))
sfx("scream", tone(900, 0.7, "saw", 0.5, glide=250, vibrato=0.06))
sfx("laugh", mix(*[tone(300 + 40 * k, 0.09, "square", 0.35)[int(0.11 * k * SR):] for k in range(5)]))
sfx("eliminate", mix(tone(196, 0.5, "tri", 0.5), tone(98, 0.9, "tri", 0.5)[int(0.3 * SR):],
                     noise(0.6, 0.4, 0.2, 2)))
sfx("fanfare", mix(*[tone(f, 0.16, "square", 0.3)[int(0.14 * k * SR):]
                     for k, f in enumerate([523, 659, 784, 1046, 784, 1046])]))
sfx("earth_boom", mix(noise(2.2, 1.0, 0.1, 1.0), tone(40, 2.0, "sine", 0.9, glide=18)))
sfx("disaster", mix(noise(0.5, 0.6, 0.4, 1.5), tone(240, 0.5, "saw", 0.3, glide=60)))

# --- title music: satirical little march, 8 bars, loops ---
def music():
    bpm = 132
    beat = 60.0 / bpm
    lead = [  # (midi, beats) — oom-pah-pah satire march in C minor
        (60, 1), (63, 1), (67, 1), (72, 1), (71, 1), (67, 1), (63, 1), (60, 1),
        (58, 1), (62, 1), (65, 1), (70, 1), (69, 1), (65, 1), (62, 1), (58, 1),
        (60, 1), (63, 1), (67, 1), (72, 1), (75, 1), (72, 1), (67, 1), (63, 1),
        (62, 1), (65, 1), (68, 1), (74, 1), (72, 2), (67, 2),
    ]
    bass = [36, 43, 36, 43, 34, 41, 34, 41, 36, 43, 36, 43, 38, 45, 36, 43]
    total = sum(b for _, b in lead) * beat
    n = int(total * SR)
    out = [0.0] * n
    # lead square
    t0 = 0.0
    for midi, beats in lead:
        f = 440 * 2 ** ((midi - 69) / 12)
        seg = tone(f, beats * beat * 0.9, "square", 0.22)
        s0 = int(t0 * SR)
        for i, v in enumerate(seg):
            if s0 + i < n:
                out[s0 + i] += v
        t0 += beats * beat
    # bass triangle oom-pah
    for k, midi in enumerate(bass):
        f = 440 * 2 ** ((midi - 69) / 12)
        seg = tone(f, beat * 0.8, "tri", 0.35)
        s0 = int(k * 2 * beat * SR)
        for i, v in enumerate(seg):
            if s0 + i < n:
                out[s0 + i] += v
        pah = tone(f * 2, beat * 0.4, "square", 0.12)
        s1 = int((k * 2 + 1) * beat * SR)
        for i, v in enumerate(pah):
            if s1 + i < n:
                out[s1 + i] += v
    # snare noise on off-beats
    for k in range(int(total / beat)):
        seg = noise(0.08, 0.18, 0.9, 3)
        s0 = int((k + 0.5) * beat * SR)
        for i, v in enumerate(seg):
            if s0 + i < n:
                out[s0 + i] += v
    write_wav(os.path.join(ROOT, "music", "title_march.wav"), out)


music()
print("done")