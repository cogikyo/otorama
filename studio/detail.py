import numpy as np

from audio import RATE


HOP = 256
WARMUP = 2 * RATE // HOP
KAISER = np.array(
    [
        0.3060525279,
        -0.0740847331,
        0.0226559348,
        -0.0052858296,
        0.0006723771,
        -0.0000102771,
    ],
    "f4",
)


def exp2(x):
    x = np.clip(x, -60, 60)
    n = np.floor(x + 0.5)
    f = x - n
    p = 1 + f * (
        0.69314718
        + f * (0.24022651 + f * (0.05550411 + f * (0.00961813 + f * 0.00133336)))
    )
    return np.ldexp(p, n.astype("i4"))


def sin01(u):
    y = 4 * np.abs((u - 0.25) % 1 - 0.5) - 1
    v = y * y
    return y * (
        (((0.0001515 * v - 0.0046738) * v + 0.0796897) * v - 0.6459637) * v + 1.5707963
    )


class Detail:
    def __init__(self, pcm):
        self.pcm = pcm
        self.hop = 0
        self.samples = np.zeros((5, 512, 2), "f4")
        self.parity = [0] * 4
        self.tail = self.settle = 0
        self.baseline = self.strength = self.hit_at = 0
        self.groups = np.full(12, -85, "f4")
        self.first = True
        self.last_at = -RATE
        self.last = np.full((96, 2), -150, "f4")
        self.rev = np.array([int(f"{i:09b}"[::-1], 2) for i in range(512)])
        h = 0.5 - 0.5 * sin01(np.arange(512, dtype="f4") / 512 + 0.25)
        self.window = (h * (h * (4 / 3)))[self.rev, None]
        self.twiddles = []
        for i in range(9):
            half = 1 << i
            u = np.arange(half, dtype="f4") / (2 * half)
            self.twiddles.append((sin01(u + 0.25), -sin01(u)))
        edge = 30 * np.float32(8000 / 30) ** (np.arange(97, dtype="f4") / 96)
        ideal = np.clip(np.log2(5400 / np.sqrt(edge[1:] * edge[:-1])), 0, 4)
        depth, band = np.nonzero(np.abs(np.arange(5)[:, None] - ideal) < 1)
        self.band = band
        self.weight = (1 - np.abs(depth - ideal[band])).astype("f4")[:, None]
        bins = (512 << depth).astype("f4") / RATE
        lo = edge[band] * bins
        hi = edge[band + 1] * bins
        start = lo.astype(int)
        lengths = np.ceil(hi).astype(int) - start + 1
        self.begins = lengths.cumsum() - lengths
        s = np.repeat(np.arange(len(lo)), lengths)
        k = start[s] + np.arange(len(s)) - self.begins[s]
        self.octave = depth[s]
        self.k = k
        self.lo = (lo[s] - k.astype("f4"))[:, None]
        self.hi = (hi[s] - k.astype("f4"))[:, None]

    def push(self, block):
        for i, ring in enumerate(self.samples):
            n = len(block)
            if not n:
                break
            ring[:-n] = ring[n:]
            ring[-n:] = block
            if i == 4:
                break
            mid = np.arange(2 - self.parity[i], n + 1, 2) + 512 - n - 12
            self.parity[i] = (self.parity[i] + n) % 2
            block = ring[mid] * 0.5
            for j, w in enumerate(KAISER):
                off = 2 * j + 1
                block += w * (ring[mid - off] + ring[mid + off])

    def spectrum(self):
        z = self.samples[:, self.rev] * self.window
        z = np.ascontiguousarray(z)
        for wr, wi in self.twiddles:
            h = len(wr)
            buf = z.reshape(-1, 2 * h, 2)
            a, b = buf[:, :h], buf[:, h:]
            re = wr * b[:, :, 0] - wi * b[:, :, 1]
            im = wr * b[:, :, 1] + wi * b[:, :, 0]
            b[:, :, 0] = a[:, :, 0] - re
            b[:, :, 1] = a[:, :, 1] - im
            a[:, :, 0] += re
            a[:, :, 1] += im
        pos = z[:, 1:256]
        neg = z[:, :256:-1]
        plus = pos + neg
        minus = (pos - neg)[:, :, ::-1]
        db = 10 * np.log10(
            np.maximum(1e-15, (plus * plus + minus * minus) * (2 / 512) ** 2)
        )
        k = self.k - 1
        a, b, c = (db[self.octave, k + i] for i in (-1, 0, 1))
        slope = 0.5 * (c - a)
        curve = 0.5 * ((b - a) + (b - c))
        peak = (b > a) & (b >= c)
        x = np.clip(0.5 * slope / np.where(peak, curve, 1), self.lo, self.hi)
        best = np.where(
            peak,
            b + x * (slope - x * curve),
            np.where(
                self.lo > 0,
                b + (c - b) * self.lo,
                np.where(self.hi < 0, b + (a - b) * -self.hi, b),
            ),
        )
        amplitude = exp2(
            np.maximum(-150, np.maximum.reduceat(best, self.begins, axis=0)) / 6.0206
        )
        levels = np.zeros((96, 2), "f4")
        np.add.at(levels, self.band, amplitude * self.weight)
        return np.clip(20 * np.log10(levels), -150, 64)

    def record(self, block):
        mag = np.max(abs(block), axis=1)
        peak = mag.max()
        active = mag > 7e-5
        if not self.tail and not active.any():
            return None, 0.0
        if not self.tail:
            block = block[active.argmax() :]
        if active.any():
            self.tail = 1 + ((512 + 24) * 16 + HOP - 1) // HOP
        self.push(block)
        db = self.spectrum()
        floor = max(-85, db.max() - 65)
        avg = np.maximum(db.max(axis=1), floor).reshape(12, 8).mean(axis=1)
        self.groups = np.maximum(self.groups, floor)
        delta = avg - self.groups
        self.groups += delta / 3
        hit = (
            1 - max(0.001, self.baseline) / peak
            if peak > max(0.001, 2 * self.baseline)
            else 0.0
        )
        if not self.settle and peak > 0.001:
            hit = max(hit, min(1, (delta.max() - 7) / 13))
        if hit > 0:
            self.settle = 20
        self.settle = max(0, self.settle - 1)
        self.tail -= 1
        self.baseline = max(peak, self.baseline * 0.95) if self.tail else 0
        return (db if db.max() >= -120 or hit else None), hit

    def pulse(self, now):
        return max(0, self.strength - (now - self.hit_at) / (RATE * 0.12))

    def at(self, now, period):
        missed = 0.0
        fresh = None
        end = min(now, len(self.pcm)) // HOP
        start = max(0, end - WARMUP) if self.first else self.hop
        for i in range(start, end):
            stamp = (i + 1) * HOP
            block = self.pcm[stamp - HOP : stamp]
            db, hit = self.record(block)
            if hit:
                self.strength = max(hit, self.pulse(stamp))
                self.hit_at = stamp
                if not self.first and now - stamp <= RATE:
                    missed = max(missed, hit)
            if db is not None and now - stamp <= period + HOP + 384:
                self.last_at = stamp
                self.last = db
                fresh = db if fresh is None else np.maximum(fresh, db)
        self.hop = end
        self.first = False
        if fresh is None:
            fresh = (
                self.last
                if now - self.last_at <= HOP + 384
                else np.full_like(self.last, -150)
            )
        return fresh, float(max(missed, self.pulse(now)))
