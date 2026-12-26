import math
import subprocess

import numpy as np


RATE = 48000
HOP = 240
HZ = RATE // HOP
RELEASE = 0.16
EDGES = np.geomspace(30, 18000, 193)
CENTERS = np.sqrt(EDGES[:-1] * EDGES[1:])


def decode(song):
    if song.suffix == ".f32":
        return np.memmap(song, dtype="<f4", mode="r").reshape(-1, 2)
    cmd = [
        "ffmpeg",
        "-nostdin",
        "-v",
        "error",
        "-i",
        str(song.resolve()),
        "-map",
        "0:a:0",
        "-ac",
        "2",
        "-ar",
        str(RATE),
        "-f",
        "f32le",
        "-",
    ]
    return np.frombuffer(subprocess.check_output(cmd), "<f4").reshape(-1, 2)


class FilterBank:
    def __init__(self, n, start, end):
        self.n = n
        win = np.hanning(n).astype("f4")
        self.window = (2 * win / win.sum())[:, None]
        centers = CENTERS[start:end] * (2 * n / RATE)
        self.low = centers.astype(int)
        self.weight = (centers - self.low)[:, None].astype("f4")
        edges = np.ceil(EDGES[start : end + 1] * (2 * n / RATE)).astype(int)
        self.first = edges[:-1]
        self.stop = edges[-1]
        self.valid = (np.diff(edges) > 0)[:, None]

    def measure(self, wave):
        bins = np.abs(np.fft.rfft(wave[-self.n :] * self.window, 2 * self.n, axis=0))
        middle = bins[self.low] * (1 - self.weight) + bins[self.low + 1] * self.weight
        peaks = np.maximum.reduceat(bins[: self.stop], self.first, axis=0)
        return np.maximum(middle, peaks * self.valid)


class Centered:
    def __init__(self, ahead):
        self.ahead = ahead
        centers = np.sqrt(EDGES[:-1:4] * EDGES[4::4])
        self.split = np.searchsorted(centers, 400)
        self.past = np.zeros((2 * math.ceil(ahead / HOP) + 1, 48, 2), "f4")
        self.age = np.arange(len(self.past))

    def advance(self, target):
        self.past[1:] = self.past[:-1]
        self.past[0] = target

    def at(self, remainder):
        out = np.empty((48, 2), "f4")
        for bands, n in (
            (slice(None, self.split), 4096),
            (slice(self.split, None), 1024),
        ):
            center = max(0, (self.ahead - remainder - (n - 1) / 2) / HOP)
            w = np.exp(-0.5 * ((self.age - center) / (HZ * 0.045)) ** 2)
            w *= np.clip(2 * center + 1 - self.age, 0, 1)
            out[bands] = np.einsum("i,ijk->jk", w / w.sum(), self.past[:, bands])
        return out


class Audio:
    def __init__(self, pcm, start):
        self.pcm = pcm
        self.wave = np.zeros((4096, 2), "f4")
        self.fine = np.zeros((192, 4), "f4")
        self.bands = np.zeros((48, 2), "f4")
        self.history = np.zeros((256, 192, 4), "f4")
        warmup = 4 * len(self.history) + math.ceil(20 * RELEASE * HZ)
        self.tick = max(-1, start // HOP - warmup)
        split = np.searchsorted(CENTERS, 400)
        self.banks = FilterBank(4096, 0, split), FilterBank(1024, split, 192)
        self.energy = np.zeros(3 * HZ)

    def waveform(self, sample):
        end = sample + 1
        start = end - len(self.wave)
        first, last = max(0, start), min(len(self.pcm), end)
        if first != start or last != end:
            self.wave.fill(0)
        if last > first:
            self.wave[first - start : last - start] = self.pcm[first:last]

    def spectrum(self):
        raw = np.concatenate([b.measure(self.wave) for b in self.banks])
        self.fine[:, :2] = raw
        db = np.clip(1 + np.log10(np.maximum(raw, 1e-6)) * (20 / 72), 0, 1)
        smooth = self.fine[:, 2:]
        decay = np.where(
            db > smooth, math.exp(-1 / (HZ * 0.018)), math.exp(-1 / (HZ * RELEASE))
        )
        smooth[:] = db + decay * (smooth - db)
        self.bands[:] = raw.reshape(48, 4, 2).max(axis=1)
