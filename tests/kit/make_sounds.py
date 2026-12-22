"""The addon's sounds, made from nothing but math: Media/Sound/*.ogg. Needs numpy and ffmpeg.

python make_sounds.py            all of them (a few seconds)
python make_sounds.py Snow Cave  only those

All sit around D, so a place's sound and the gear's go together. Short, soft at both ends, equally loud.
"""
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, "..", "..", "Media", "Sound"))
RATE = 44100
LOUD, GEAR_LOUD = -21.0, -18.5  # LUFS: a place's sound lies under the gear's
GEAR = ("Chime", "Harp", "Bell", "Crystals")
TAU = 2 * np.pi
D2, A2, D3, F3, G3, A3, D4, E4, F4, G4, A4, D5, E5, FS5, A5, D6, E6, FS6, A6 = (
    440 * 2 ** (n / 12) for n in (-31, -24, -19, -16, -14, -12, -7, -5, -4, -2, 0, 5, 7, 9, 12, 17, 19, 21, 24))


class Track:
    def __init__(self, seconds, seed):
        self.n = int(seconds * RATE)
        self.t = np.arange(self.n) / RATE
        self.rng = np.random.default_rng(seed)
        self.dry = np.zeros((2, self.n))
        self.wet = np.zeros((2, self.n))

    def add(self, sound, at=0.0, gain=1.0, pan=0.0, room=0.35):
        """A mono sound, `at` seconds in; pan -1 to 1; room: how much of it the space answers."""
        start = int(at * RATE)
        sound = sound[:max(0, self.n - start)]
        for side, level in enumerate((np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4))):
            self.dry[side, start:start + sound.size] += sound * gain * level
            self.wet[side, start:start + sound.size] += sound * gain * level * room

    def time(self, seconds):
        return np.arange(int(seconds * RATE)) / RATE

    # --- things that sound ---

    def tone(self, pitch, seconds, rise, fall, parts=((1, 1.0),), wobble=0.0, wobble_rate=5.0):
        """Partials (multiple, level[, extra fall]); `fall`: how fast it dies away, a second."""
        t = self.time(seconds)
        phase = TAU * pitch * (t + wobble * (1 - np.cos(TAU * wobble_rate * t)) / (TAU * wobble_rate) * np.clip(t / 0.6, 0, 1))
        out = np.zeros_like(t)
        for part in parts:
            out += part[1] * np.sin(part[0] * phase) * np.exp(-t * (fall + (part[2] if len(part) > 2 else 0)))
        return out * np.clip(t / rise, 0, 1) ** 1.5 * edge(t, seconds)

    def pluck(self, pitch, seconds=2.4, soft=1.0):
        return self.tone(pitch, seconds, 0.006, 2.0, ((1, 1), (2.001, 0.42 * soft, 1.6), (3.003, 0.20 * soft, 3.2), (4.01, 0.08 * soft, 5)))

    def glass(self, pitch, seconds=2.4):
        return self.tone(pitch, seconds, 0.004, 2.1, ((1, 1), (2.76, 0.30, 3.5), (5.40, 0.10, 8), (0.5, 0.10)))

    def bell(self, pitch, seconds=4.0, fall=0.8):
        return self.tone(pitch, seconds, 0.008, fall, ((0.5, 0.5), (1, 1, 0.5), (1.2, 0.42, 0.8), (1.5, 0.30, 1.2), (2, 0.45, 1.4),
                                                       (2.74, 0.18, 2.6), (3.76, 0.09, 4)))

    def noise(self, seconds, low, high, seed=0):
        """Air between two frequencies, with soft shoulders."""
        n = int(seconds * RATE)
        spectrum = np.fft.rfft(np.random.default_rng(self.rng.integers(1 << 30) + seed).normal(size=n))
        f = np.fft.rfftfreq(n, 1 / RATE) + 1e-6
        spectrum *= 1 / np.sqrt(1 + (low / f) ** 6) / np.sqrt(1 + (f / high) ** 6)
        out = np.fft.irfft(spectrum, n)
        return out / (out.std() + 1e-9) * 0.25

    def wind(self, seconds, low, high, gusts=2.0):
        """Two bands of air that swell against each other, so it seems to move."""
        t = self.time(seconds)
        a, b = self.noise(seconds, low, (low + high) / 2), self.noise(seconds, (low + high) / 2, high)
        k = 0.5 + 0.5 * np.sin(TAU * gusts / seconds * t - 1.2)
        return (a * (1 - 0.6 * k) + b * k * 0.8) * np.sin(np.pi * t / seconds) ** 1.2

    def chirp(self, start, end, seconds, bend=1.0, trill=0.0, trill_rate=28):
        t = self.time(seconds)
        k = (t / seconds) ** bend
        pitch = start + (end - start) * k + trill * np.sin(TAU * trill_rate * t)
        return np.sin(TAU * np.cumsum(pitch) / RATE) * np.sin(np.pi * t / seconds) ** 1.5

    def drop(self, pitch, seconds=0.16):
        """A drop of water: a small ring whose pitch jumps up."""
        t = self.time(seconds)
        return np.sin(TAU * np.cumsum(pitch * (1 + 1.1 * (t / seconds) ** 2)) / RATE) * np.exp(-t * 26) * np.clip(t / 0.003, 0, 1) * edge(t, seconds)

    def voices(self, pitch, seconds, rise, fall_at):
        """A few singers on 'oo', a little apart from each other."""
        t = self.time(seconds)
        out = np.zeros_like(t)
        for index in range(5):
            detune = 1 + (index - 2) * 0.0035
            shake = 0.0045 * np.sin(TAU * (4.6 + 0.3 * index) * t + index)
            phase = TAU * pitch * detune * np.cumsum(1 + shake) / RATE + index * 1.7
            for k in range(1, 7):
                f = pitch * k
                shape = np.exp(-((f - 380) / 260) ** 2) + 0.30 * np.exp(-((f - 850) / 300) ** 2) + 0.03
                out += shape * np.sin(k * phase)
        return out / 5 * np.clip(t / rise, 0, 1) ** 1.4 * np.clip((seconds - t) / (seconds - fall_at), 0, 1) ** 1.5

    def flute(self, notes, breath=0.10):
        """(pitch, seconds) one after another, sliding a little from one to the next."""
        pitch = np.concatenate([np.full(int(s * RATE), p) for p, s in notes])
        glide = int(0.035 * RATE)
        pitch = np.convolve(np.pad(pitch, glide, "edge"), np.ones(glide) / glide, "same")[glide:-glide]
        t = np.arange(pitch.size) / RATE
        total = pitch.size / RATE
        pitch = pitch * (1 + 0.006 * np.sin(TAU * 5.1 * t) * np.clip(t - 0.3, 0, 1))
        phase = TAU * np.cumsum(pitch) / RATE
        level = np.clip(t / 0.14, 0, 1) * np.clip((total - t) / 0.6, 0, 1)
        air = self.noise(total + 0.01, 700, 3200)[:t.size]
        return (np.sin(phase) + 0.28 * np.sin(2 * phase) + 0.10 * np.sin(3 * phase) + air * breath * 4) * level

    def horn(self, pitch, seconds, peak):
        """Brass from far away: it opens as it swells."""
        t = self.time(seconds)
        swell = np.where(t < peak, np.sin(np.pi / 2 * t / peak) ** 2, np.cos(np.pi / 2 * np.clip((t - peak) / (seconds - peak), 0, 1)) ** 1.5)
        out = np.zeros_like(t)
        for voice in (0.9975, 1.0025):
            for k in range(1, 9):
                out += np.sin(TAU * pitch * voice * k * t + k) * swell ** (0.6 + 0.35 * k) / k ** 1.15
        return out * 0.5

    # --- done ---

    def finish(self, size=1.6, tone=5200):
        """The space around it: `size` seconds of echo, darker with a lower `tone`."""
        n = int(size * RATE)
        t = np.arange(n) / RATE
        out = np.zeros_like(self.dry)
        length = 1 << int(np.ceil(np.log2(self.n + n)))
        f = np.fft.rfftfreq(length, 1 / RATE)
        for side in range(2):
            echo = np.random.default_rng(90 + side).normal(size=n) * np.exp(-t * 6.9 / size) * np.clip(t / 0.02, 0, 1)
            echo /= np.sqrt((echo ** 2).sum())
            wet = np.fft.irfft(np.fft.rfft(self.wet[side], length) * np.fft.rfft(echo, length) / np.sqrt(1 + (f / tone) ** 4), length)[:self.n]
            out[side] = self.dry[side] + wet
        spectrum = np.fft.rfft(out, axis=1)
        low = np.fft.rfftfreq(self.n, 1 / RATE)
        out = np.fft.irfft(spectrum * (low ** 4 / (low ** 4 + 38.0 ** 4)), self.n, axis=1)
        return out * np.clip((self.n / RATE - self.t) / 0.9, 0, 1) ** 1.5 * np.clip(self.t / 0.006, 0, 1)


def edge(t, seconds):
    return np.clip((seconds - t) / 0.03, 0, 1)


# --- places --------------------------------------------------------------------------------------

def forest():
    s = Track(4.2, 1)
    s.add(s.wind(4.0, 500, 2600), 0, 0.16, 0.2, 0.2)
    s.add(s.flute(((D5, 0.55), (A4, 0.5), (E5, 1.5)), 0.06), 0.35, 0.16, -0.1, 0.9)
    for at, start, end, pan in ((0.25, 3100, 4000, 0.6), (0.43, 3900, 3000, 0.6), (0.60, 3200, 4300, 0.6),
                                (1.75, 4300, 3400, -0.7), (1.92, 4300, 3400, -0.7), (2.09, 4300, 3300, -0.7)):
        s.add(s.chirp(start, end, 0.12, 0.8, 90), at, 0.055, pan, 1.2)
    s.add(s.pluck(D4, 3, 0.6), 0.35, 0.15, 0.2, 0.7)
    return s.finish(1.5)


def mountain():
    s = Track(4.8, 2)
    s.add(s.wind(4.6, 180, 1100, 1.5), 0, 0.30, -0.4, 0.3)
    s.add(s.wind(4.6, 260, 1500, 2.2), 0, 0.22, 0.5, 0.3)
    s.add(s.horn(D3, 3.2, 1.2), 0.3, 0.26, -0.2, 1.4)
    s.add(s.horn(A3, 2.8, 1.2), 0.75, 0.17, 0.25, 1.4)
    return s.finish(3.0, 2600)


def snow():
    s = Track(4.6, 3)
    s.add(s.wind(4.4, 900, 4200, 1.6), 0, 0.10, 0.3, 0.3)
    for at, pitch, gain, pan in ((0.10, D6, 0.22, -0.3), (0.32, A5, 0.20, 0.3), (0.62, E6, 0.17, -0.6), (0.98, A6, 0.10, 0.6),
                                 (1.40, FS6, 0.12, -0.2), (1.95, D6, 0.09, 0.5), (2.5, A6, 0.05, -0.5)):
        s.add(s.glass(pitch), at, gain, pan, 0.9)
    s.add(s.tone(D4, 4, 0.9, 0.5, ((1, 1), (1.5, 0.4), (2.005, 0.3))), 0.1, 0.10, 0, 0.6)
    return s.finish(2.6, 7500)


def desert():
    s = Track(4.8, 4)
    s.add(s.wind(4.6, 1200, 5200, 2.4), 0, 0.10, 0.5, 0.1)
    s.add(s.wind(4.6, 240, 900, 1.4), 0, 0.17, -0.4, 0.2)
    # (a low reed, its second step half a tone up: warm and far)
    s.add(s.flute(((A4, 0.75), (A4 * 2 ** (1 / 12), 0.22), (A4, 0.28), (G4, 0.35), (F4 * 2 ** (1 / 12), 0.25), (D4, 1.5)), 0.13), 0.35, 0.20, 0.1, 0.8)
    s.add(s.tone(D3, 4.2, 0.5, 0.35, ((1, 1), (2, 0.35), (3, 0.20), (4, 0.08)), 0.002, 4), 0.2, 0.12, 0, 0.4)
    return s.finish(1.9, 3600)


def waste():
    s = Track(4.8, 5)
    s.add(s.wind(4.7, 150, 700, 1.3), 0, 0.42, -0.5, 0.3)
    s.add(s.wind(4.7, 420, 900, 2.6), 0, 0.22, 0.5, 0.5)
    s.add(s.tone(D2, 4.5, 1.0, 0.25, ((1, 0.7), (2, 0.6), (3, 0.42), (4.02, 0.2), (5, 0.1)), 0.004, 0.7), 0.1, 0.24, 0, 0.4)
    # something loose and iron, far off
    for at, gain, pan in ((1.15, 0.10, 0.6), (1.62, 0.05, 0.65)):
        s.add(s.tone(311, 2.4, 0.004, 2.4, ((1, 1), (2.32, 0.7, 1), (3.87, 0.4, 2), (5.11, 0.2, 4)), 0.004, 3), at, gain, pan, 1.5)
    return s.finish(2.8, 2400)


def marsh():
    s = Track(4.4, 6)
    s.add(s.noise(4.3, 1800, 5200) * np.sin(np.pi * s.time(4.3) / 4.3), 0, 0.045, 0, 0.2)

    def frog(pitch, seconds, rate):
        t = s.time(seconds)
        pulses = np.clip(np.sin(TAU * rate * t), 0, 1) ** 2
        body = sum(np.sin(TAU * pitch * k * t + k) * g for k, g in ((1, 1), (2, 0.7), (3, 0.45), (5, 0.15)))
        return body * pulses * np.sin(np.pi * t / seconds) ** 0.8
    for at, pitch, seconds, rate, gain, pan in ((0.30, 210, 0.34, 31, 0.13, -0.6), (0.78, 210, 0.38, 31, 0.13, -0.6), (1.45, 285, 0.26, 40, 0.09, 0.7),
                                                (1.80, 285, 0.28, 40, 0.09, 0.7), (2.35, 195, 0.40, 29, 0.09, -0.4)):
        s.add(frog(pitch, seconds, rate), at, gain, pan, 0.7)
    for at, pitch, pan in ((0.12, 420, 0.3), (0.21, 560, 0.35), (1.18, 380, -0.2), (1.25, 500, -0.2), (1.33, 690, -0.15), (2.75, 460, 0.4), (2.84, 610, 0.4)):
        s.add(s.drop(pitch, 0.2), at, 0.26, pan, 0.6)
    s.add(s.tone(D3, 4, 0.9, 0.4, ((1, 1), (1.5, 0.45), (2.01, 0.35), (2.38, 0.18)), 0.003, 1.1), 0, 0.17, 0, 0.5)
    return s.finish(1.6, 3800)


def haunted():
    s = Track(5.0, 7)
    s.add(s.wind(4.8, 260, 1300, 1.8), 0, 0.12, 0.4, 0.5)
    for pitch, at, gain, pan in ((D4, 0.15, 0.34, -0.4), (F4, 0.65, 0.28, 0.4), (A3, 0.35, 0.28, 0.0)):
        s.add(s.voices(pitch, 4.0, 1.0, 1.7), at, gain, pan, 1.1)
    s.add(s.bell(D3, 4.4, 0.7), 0.1, 0.15, 0.1, 1.0)
    s.add(s.chirp(A5, F4 * 2, 1.5, 0.7, 6, 5.5), 1.5, 0.030, -0.6, 2.2)
    return s.finish(3.4, 3000)


def cave():
    s = Track(4.8, 8)
    for at, pitch, gain, pan in ((0.10, 900, 0.42, -0.4), (0.74, 1250, 0.30, 0.5), (0.90, 760, 0.22, 0.45), (1.70, 1050, 0.26, -0.7), (2.60, 880, 0.16, 0.2)):
        s.add(s.drop(pitch, 0.22), at, gain, pan, 2.2)
    s.add(s.tone(D2, 4.5, 0.8, 0.35, ((1, 0.8), (2, 0.7), (3, 0.32), (4.01, 0.12)), 0.003, 0.5), 0, 0.15, 0, 0.5)
    s.add(s.tone(A4, 3.5, 0.9, 0.8, ((1, 1), (2.01, 0.2)), 0.003, 3), 0.7, 0.045, 0.3, 2.0)
    s.add(s.noise(4.6, 90, 320) * np.sin(np.pi * s.time(4.6) / 4.6), 0, 0.12, 0, 0.6)
    return s.finish(3.8, 3400)


def volcanic():
    s = Track(4.8, 9)
    t = s.time(4.6)
    rumble = s.noise(4.6, 45, 130) * (0.7 + 0.3 * np.sin(TAU * 1.7 * t) * np.sin(TAU * 0.6 * t)) + 0.35 * s.noise(4.6, 130, 420)
    s.add(rumble * np.sin(np.pi * t / 4.6) ** 0.8, 0, 0.55, 0, 0.25)
    s.add(s.horn(D2, 3.6, 1.3), 0.2, 0.30, 0, 0.8)
    s.add(s.horn(A2, 3.2, 1.3), 0.5, 0.16, 0.2, 0.8)
    for _ in range(46):  # embers
        at, size = 0.3 + 3.6 * s.rng.random(), s.rng.random()
        u = s.time(0.03)
        s.add(s.noise(0.03, 1500, 7000)[:u.size] * np.exp(-u * (240 + 400 * size)), at, 0.35 + 0.9 * size ** 3, s.rng.uniform(-0.8, 0.8), 0.5)
    return s.finish(2.2, 2600)


def city():
    s = Track(4.8, 10)
    s.add(s.bell(D4, 4.6, 0.7), 0.10, 0.24, -0.35, 0.8)
    s.add(s.bell(A3, 4.0, 0.7), 0.95, 0.20, 0.35, 0.8)
    for index, pitch in enumerate((D4, A4, D5, FS5, A5)):
        s.add(s.pluck(pitch, 3), 1.75 + index * 0.075, 0.13 - index * 0.012, -0.2 + index * 0.1, 0.7)
    return s.finish(2.2, 4200)


# --- night, day and water ------------------------------------------------------------------------

def night():
    s = Track(5.0, 11)
    t = s.time(4.8)
    for pitch, rate, pan, gain, shift in ((4250, 1.55, 0.7, 0.055, 0.0), (3900, 1.25, -0.7, 0.045, 0.3)):  # crickets: three beats, a rest
        song = (t * rate + shift) % 1
        beats = np.clip(np.sin(np.pi * np.clip(song / 0.38, 0, 1) * 3), 0, 1) ** 1.2 * (song < 0.38) + np.clip(-np.sin(np.pi * np.clip(song / 0.38, 0, 1) * 3), 0, 1) ** 1.2 * (song < 0.38)
        s.add(np.sin(TAU * pitch * t) * (0.6 + 0.4 * np.sin(TAU * 52 * t)) * beats * np.sin(np.pi * t / 4.8) ** 0.6, 0, gain, pan, 0.5)
    for at, seconds, gain in ((0.75, 0.26, 0.6), (1.18, 0.20, 0.45), (1.46, 0.75, 1.0)):  # an owl
        u = s.time(seconds)
        pitch = 392 * (1 + 0.035 * np.sin(np.pi * u / seconds) - 0.02 * u / seconds)
        phase = TAU * np.cumsum(pitch) / RATE
        s.add((np.sin(phase) + 0.12 * np.sin(2 * phase)) * np.sin(np.pi * u / seconds) ** 0.9, at, 0.13 * gain, -0.35, 1.8)
    s.add(s.glass(A5, 3), 0.15, 0.07, 0.3, 1.2)
    s.add(s.glass(D5, 3), 0.40, 0.08, -0.1, 1.2)
    s.add(s.tone(D3, 4.4, 1.0, 0.4, ((1, 1), (1.5, 0.5), (2.004, 0.4))), 0.1, 0.13, 0, 0.6)
    return s.finish(2.8, 4200)


def day():
    s = Track(4.4, 12)
    for index, pitch in enumerate((D4, A4, D5, FS5, A5, D6)):
        s.add(s.pluck(pitch, 3.2), 0.05 + index * 0.13, 0.20 - index * 0.018, -0.5 + index * 0.2, 0.8)
    for pitch, gain in ((D4, 0.10), (A4, 0.07), (FS5, 0.045)):
        s.add(s.tone(pitch, 4, 1.2, 0.4, ((1, 1), (2.003, 0.3), (3, 0.1))), 0.2, gain, 0, 0.7)
    for at, start, end in ((1.55, 2900, 3900), (1.72, 3900, 3300), (1.86, 3300, 4400), (2.02, 4400, 3500)):
        s.add(s.chirp(start, end, 0.13, 0.7, 70), at, 0.045, 0.5, 1.2)
    return s.finish(1.9, 6500)


def splash(s, seconds, low, high):
    t = s.time(seconds)
    return (s.noise(seconds, low, high * 0.45) + 0.7 * s.noise(seconds, high * 0.45, high) * np.exp(-t * 4)) * np.clip(t / 0.02, 0, 1) * np.exp(-t * 3.4)


def water():
    s = Track(4.0, 13)
    s.add(splash(s, 2.2, 260, 4200), 0.0, 0.34, -0.1, 0.4)
    s.add(s.noise(3.6, 90, 420) * np.sin(np.pi * s.time(3.6) / 3.6) ** 1.3, 0.2, 0.26, 0.1, 0.4)
    for _ in range(22):  # bubbles, up and away
        at = 0.35 + 2.4 * s.rng.random() ** 1.3
        s.add(s.drop(s.rng.uniform(300, 900) * (1 + 0.15 * at), 0.13), at, 0.22 * (1 - at / 4), s.rng.uniform(-0.7, 0.7), 0.7)
    s.add(s.tone(D4, 3.6, 0.7, 0.8, ((1, 1), (1.5, 0.5), (2.01, 0.3)), 0.006, 2.2), 0.3, 0.12, 0, 0.8)
    return s.finish(1.7, 2600)


def shore():
    s = Track(3.4, 14)
    s.add(splash(s, 1.4, 700, 6500), 0.0, 0.20, 0.1, 0.3)
    for _ in range(16):  # it runs off you
        at = 0.15 + 1.9 * s.rng.random() ** 1.6
        s.add(s.drop(s.rng.uniform(900, 2100), 0.10), at, 0.20 * (1 - at / 2.6), s.rng.uniform(-0.7, 0.7), 0.6)
    for at, pitch in ((0.30, A4), (0.44, D5), (0.58, E5)):
        s.add(s.pluck(pitch, 2.4, 0.7), at, 0.13, 0, 0.7)
    return s.finish(1.3, 6000)


# --- the gear ------------------------------------------------------------------------------------

def chime():
    """A soft breath of glass and air: the addon's first sound, kept as it was."""
    t = np.arange(int(RATE * 2.6)) / RATE
    out = np.zeros_like(t)
    for start, pitch, gain in ((0.0, 392.0, 0.5), (0.11, 587.33, 0.42), (0.24, 880.0, 0.26), (0.40, 1174.66, 0.14)):
        u = np.clip(t - start, 0, None)
        rise = np.clip(u / 0.09, 0, 1) ** 2
        for k, part, fall in ((1, 1.0, 1.9), (2.004, 0.22, 3.2), (3.01, 0.07, 5.0)):
            out += gain * part * rise * np.exp(-u * fall) * np.sin(TAU * pitch * k * u)
    air = np.convolve(np.random.default_rng(5).normal(size=t.size), np.ones(24) / 24, "same")
    out += air * 0.10 * np.sin(np.pi * np.clip(t / 1.5, 0, 1)) ** 2
    for delay, gain in ((0.071, 0.26), (0.127, 0.18), (0.211, 0.12)):
        n = int(delay * RATE)
        out[n:] += out[:-n] * gain
    return np.stack([out * np.clip((2.6 - t) / 0.5, 0, 1)] * 2)


def harp():
    s = Track(3.2, 16)
    for index, pitch in enumerate((D4, G4, A4, D5, E5, A5, D6)):
        s.add(s.pluck(pitch, 2.6), index * 0.062, 0.24 - index * 0.018, -0.5 + index / 6, 0.6)
    return s.finish(1.7, 6500)


def deep_bell():
    s = Track(4.0, 17)
    s.add(s.bell(D4, 3.8, 0.9), 0, 0.34, 0, 0.6)
    s.add(s.tone(D3, 3.4, 0.05, 1.0, ((1, 1), (2, 0.3))), 0, 0.18, 0, 0.3)
    s.add(s.glass(D6, 2), 0.18, 0.04, 0.4, 1.0)
    return s.finish(2.4, 4200)


def crystals():
    s = Track(3.2, 18)
    for index, pitch in enumerate((A5, D6, E6, A6, FS6, 2 * D6)):
        s.add(s.glass(pitch, 2), 0.02 + index * 0.085, 0.22 - index * 0.022, (-1) ** index * 0.5, 0.9)
    return s.finish(2.2, 9000)


SOUNDS = {"Forest": forest, "Mountains": mountain, "Snow": snow, "Desert": desert, "Wasteland": waste, "Marsh": marsh, "Haunted": haunted,
          "Cave": cave, "Volcano": volcanic, "City": city, "Nightfall": night, "Daybreak": day, "IntoWater": water, "BackOnLand": shore,
          "Chime": chime, "Harp": harp, "Bell": deep_bell, "Crystals": crystals}


def loudness(raw):
    text = subprocess.run(["ffmpeg", "-hide_banner", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-af", "ebur128", "-f", "null", "-"],
                          input=raw, capture_output=True, check=True).stderr.decode()
    return float(text.rsplit("I:", 1)[1].split("LUFS")[0])


def make(name):
    data = SOUNDS[name]()
    data = data / np.abs(data).max() * 0.5
    data *= 10 ** (((GEAR_LOUD if name in GEAR else LOUD) - loudness(data.T.astype(np.float32).tobytes())) / 20)
    peak = np.abs(data).max()
    if peak > 0.7:
        data *= 0.7 / peak
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-map_metadata", "-1",
                    "-c:a", "libvorbis", "-q:a", "4", path], input=data.T.astype(np.float32).tobytes(), check=True)
    return f"{name}: {data.shape[1] / RATE:.1f} s, peak {np.abs(data).max():.2f}, {os.path.getsize(path) // 1024} KB"


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ThreadPoolExecutor(6) as pool:
        for line in pool.map(make, sys.argv[1:] or SOUNDS):
            print(line)
