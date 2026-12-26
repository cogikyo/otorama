from collections import deque
import json

import numpy as np

from audio import Audio, Centered, HOP, RATE
from detail import Detail, exp2


def clean(pcm):
    data = np.asarray(pcm).copy()
    data[(abs(data) < 1e-6) | ~np.isfinite(data)] = 0
    return np.clip(data, -16, 16, out=data)


class Bars:
    def __init__(self):
        self.envelope = np.zeros((48, 2), "f4")
        self.height = np.zeros_like(self.envelope)
        self.drive = np.zeros_like(self.height)
        self.last = -RATE
        self.sample = None

    def at(self, rows, now, dt):
        window = HOP + 384
        fresh = None
        for stamp, row in rows:
            if self.last < stamp <= now and now - stamp <= window + round(dt * RATE):
                self.last, self.sample = stamp, row
                fresh = row if fresh is None else np.maximum(fresh, row)
        if fresh is None:
            fresh = self.sample if now - self.last <= window else 0
        up, down = np.float32(dt) / np.array([0.016, 0.046], "f4")
        rise, fall = exp2(np.array([-up, -down], "f4") * 1.44269504)
        self.envelope = np.maximum(fresh, (self.envelope + 0.055) * fall - 0.055)
        rising = self.envelope >= self.height
        step = np.where(rising, up, down)
        decay = np.where(rising, rise, fall)
        offset = self.drive - self.envelope
        self.height = self.envelope + decay * (
            self.height - self.envelope + offset * step
        )
        self.drive = self.envelope + decay * offset
        idle = (
            (self.envelope == 0)
            & (self.height < 0.5 / 1024)
            & (self.drive < 0.5 / 1024)
        )
        self.height[idle] = self.drive[idle] = 0
        return np.clip(self.height, 0, 1)


class Signals:
    def __init__(self, pcm, lead, fps):
        self.pcm = pcm
        self.lead = lead
        self.bank = Audio(pcm)
        self.detail = Detail(pcm)
        self.period = RATE / fps
        self.centered = Centered(lead) if lead >= 0.14 * RATE else None
        if not self.centered:
            self.rows = deque(maxlen=int((lead + self.period + 384) / HOP) + 10)
            self.cursors = {"step": Bars(), "draw": Bars()}
        self.last_row = None

    def advance(self, stamp, delivered):
        b = self.bank
        b.waveform(stamp)
        if stamp > delivered:
            b.fine.fill(0)
            b.bands.fill(0)
        else:
            b.spectrum()
        level = 20 * np.log10(np.maximum(b.bands, 1e-6))
        target = np.clip((level + 60) / 46, 0, 1)
        if self.centered:
            self.centered.advance(target)
        else:
            self.rows.append((stamp, target))
        if b.tick % 4 == 0:
            b.history[1:] = b.history[:-1]
            b.history[0] = b.fine
        b.energy[:-1] = b.energy[1:]
        b.energy[-1] = np.mean(b.wave[-HOP:] ** 2)

    def read(self, now, phase, dt):
        capture = now + self.lead
        delivered = min(capture, len(self.pcm) - 1)
        if delivered < 0:
            at = now
        elif capture - delivered > 2448:
            at = capture
        else:
            at = delivered
        b = self.bank
        while b.tick < at // HOP:
            b.tick += 1
            self.advance(b.tick * HOP, delivered)
        b.waveform(at)
        r400, r3000 = np.sqrt(b.energy[-80:].mean()), np.sqrt(b.energy.mean())
        if self.centered:
            glide = self.centered.at(self.lead + now - b.tick * HOP)
        elif phase == "init":
            glide = np.zeros((48, 2), "f4")
        else:
            glide = self.cursors[phase].at(self.rows, now, dt)
        self.row = b.tick // 4
        self.clocks = {
            "S": now,
            "t": capture,
            "D": delivered,
            "A": at,
            "H": b.tick * HOP,
            "R": self.row * 960,
        }
        self.values = {
            "uLead": self.lead / RATE,
            "uAhead": max(0, delivered - now) / RATE,
            "uNowRow": min(255, max(0, self.row - now / 960)),
            "uBuild": float((r400 - r3000) / (r400 + r3000 + 0.01)),
        }
        self.textures = {
            "uWave": b.wave,
            "uBands": b.bands,
            "uGlide": glide,
            "uHistory": b.history,
        }
        if phase == "draw":
            self.textures["uDetail"], self.values["uHit"] = self.detail.at(
                now, self.period
            )

    def dump(self, file, frame, phase, passes):
        m = passes.m
        count = 256 if self.last_row is None else min(256, self.row - self.last_row)
        self.last_row = self.row
        row = {"frame": frame, "phase": phase, **self.clocks, **passes.values}
        row["uKind"] = [p.get("kind", 0) for p, _ in m.lists[phase]]
        row["params"] = {k: np.asarray(v, "f4").tolist() for k, v in m.params.items()}
        for name, value in passes.values.items():
            if isinstance(value, float):
                row[name] = float(np.float32(value))
        for name, array in {**passes.arrays, **self.textures}.items():
            row[name] = (array[:count] if name == "uHistory" else array).tolist()
        file.write(json.dumps(row, separators=(",", ":"), allow_nan=False) + "\n")
