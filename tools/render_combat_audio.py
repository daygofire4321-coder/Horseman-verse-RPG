#!/usr/bin/env python3
"""Deterministically render original Arc 1 effects. Standard library only."""
import math
from pathlib import Path
import random
import struct
import wave

HZ = 24000
TAU = math.tau
OUT = Path(__file__).resolve().parents[1] / "assets/love_beyond/combat_audio"


class Effect:
    def __init__(self, seconds, seed):
        self.samples = [0.0] * round(HZ * seconds)
        self.random = random.Random(seed)

    def add(self, seconds, fn):
        start = round(seconds * HZ)
        for i in range(start, len(self.samples)):
            self.samples[i] += fn((i - start) / HZ)

    def tone(self, at, frequency, decay, gain, glide=0.0):
        self.add(at, lambda t: gain * math.exp(-t / decay)
                 * math.sin(TAU * (frequency * t + glide * t * t / 2)))

    def noise(self, at, low, high, decay, gain, attack=0.0012):
        slow = fast = 0.0
        alpha = 1.0 - math.exp(-TAU * high / HZ)
        beta = 1.0 - math.exp(-TAU * low / HZ)

        def tick(t):
            nonlocal slow, fast
            sample = self.random.uniform(-1.0, 1.0)
            fast += (sample - fast) * alpha
            slow += (fast - slow) * beta
            return (fast - slow) * gain * (1.0 - math.exp(-t / attack)) * math.exp(-t / decay)
        self.add(at, tick)

    def poly(self, at, frequencies, decay, gain):
        for i, hz in enumerate(frequencies):
            self.tone(at, hz, decay * (1.0 - i * 0.12), gain / (i + 1) ** 0.8)

    def write(self, name, peak):
        for i, value in enumerate(self.samples):
            fade = min(1.0, i / 28.0, (len(self.samples) - 1 - i) / 360.0)
            self.samples[i] = value * fade
        scale = peak / max(map(abs, self.samples))
        with wave.open(str(OUT / (name + ".wav")), "wb") as output:
            output.setparams((1, 2, HZ, len(self.samples), "NONE", "not compressed"))
            output.writeframes(struct.pack(f"<{len(self.samples)}h", *(round(v * scale * 32767) for v in self.samples)))


def render(name):
    s = Effect(0.24 if name in ("stone", "bounce", "arrow", "blade", "claw") else 0.4, 140 + sum(map(ord, name)))
    peak = 0.31
    if name == "ice":
        s.noise(0, 820, 6500, 0.017, 0.76)
        s.poly(0.003, (294, 1280, 2140, 3470), 0.039, 0.44)
        for at, hz in ((0.035, 1760), (0.061, 2420), (0.094, 1520), (0.132, 2850)):
            s.tone(at, hz, 0.018, 0.12, -1800)
            s.noise(at, 1800, 7300, 0.014, 0.17)
    elif name == "hammer":
        s.tone(0, 136, 0.036, 0.82, -235)
        s.tone(0.003, 244, 0.028, 0.39, -410)
        s.noise(0, 210, 2500, 0.044, 0.56)
        s.poly(0.005, (504, 931, 1712), 0.061, 0.15)
    elif name in ("stone", "bounce"):
        octave = 1.22 if name == "bounce" else 1.0
        s.poly(0, tuple(v * octave for v in (730, 1150, 2180, 3300)), 0.016, 0.63)
        s.noise(0, 680, 5400, 0.014, 0.56)
        peak = 0.24
    elif name == "fire":
        s.tone(0.003, 155, 0.053, 0.30, -252)
        s.noise(0, 82, 1900, 0.095, 0.78, 0.011)
        for at in (0.024, 0.049, 0.088, 0.111, 0.157, 0.222):
            s.noise(at, 560, 5300, 0.017, s.random.uniform(0.09, 0.26))
    elif name == "arrow":
        s.noise(0, 660, 6300, 0.027, 0.50)
        s.poly(0.003, (460, 1470, 2530), 0.031, 0.52)
        s.tone(0.031, 1860, 0.025, 0.11, -1500)
        peak = 0.27
    elif name in ("heal", "ward"):
        chord = (440, 554, 659, 880) if name == "heal" else (330, 494, 661, 990)
        for i, hz in enumerate(chord):
            at = i * (0.045 if name == "heal" else 0.012)
            s.poly(at, (hz, hz * 2, hz * 3), 0.094, 0.48 - i * 0.073)
        s.noise(0, 550, 3300, 0.066, 0.11, 0.032)
        peak = 0.24
    elif name == "gravity":
        s.tone(0, 210, 0.11, 0.48, -385)
        s.tone(0.021, 324, 0.082, 0.26, -680)
        s.noise(0.034, 125, 1330, 0.071, 0.57, 0.024)
        s.tone(0.092, 124, 0.04, 0.38, -170)
    elif name == "blade":
        s.noise(0, 900, 5600, 0.040, 0.66, 0.003)
        s.poly(0.003, (850, 1690, 2525), 0.052, 0.22)
        s.tone(0.019, 304, 0.023, 0.19, -378)
    elif name == "claw":
        for i in range(3):
            s.noise(i * 0.019, 450 + i * 200, 4700, 0.023, 0.53 - i * 0.10, 0.003)
        s.tone(0, 178, 0.032, 0.30, -400)
    elif name == "charge":
        for at in (0.0, 0.048):
            s.tone(at, 162, 0.067, 0.49, -272)
            s.noise(at, 155, 1400, 0.047, 0.53, 0.003)
    elif name == "grit":
        for i in range(7):
            s.noise(i * 0.014, 920, 5100, 0.027, 0.26 + s.random.random() * 0.21, 0.003)
        peak = 0.22
    elif name == "smoke":
        s.noise(0, 180, 2100, 0.114, 0.56, 0.023)
        s.tone(0.019, 202, 0.084, 0.19, -314)
        peak = 0.23
    else:
        s.tone(0, 188, 0.042, 0.47, -298)
        s.noise(0, 320, 3500, 0.030, 0.56, 0.002)
    s.write(name, peak)


def render_duel_storm():
    storm = Effect(0.97, 2235)
    # Fine rain over a rounded, staggered thunder tail. Leave no hard
    # cutoff when the cue gives way to the quiet cave.
    storm.noise(0.00, 780, 5800, 0.26, 0.23, 0.041)
    storm.noise(0.05, 60, 880, 0.19, 0.76, 0.018)
    storm.noise(0.145, 70, 560, 0.22, 0.42, 0.040)
    storm.noise(0.250, 156, 1400, 0.13, 0.21, 0.010)
    storm.tone(0.095, 96, 0.17, 0.12, -12)
    storm.write("duel_storm", 0.27)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for cue in ("ice", "hammer", "stone", "bounce", "fire", "arrow", "heal", "ward",
                "gravity", "blade", "claw", "charge", "grit", "smoke", "impact"):
        render(cue)
    render_duel_storm()
