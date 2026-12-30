from contextlib import nullcontext

import numpy as np

from audio import RATE
from device import check_context
from passes import Passes
from signals import Signals


class Player:
    def __init__(self, m, finish, desktop, start, pcm, lead, fps, drop=None):
        self.m, self.finish, self.desktop = m, finish, desktop
        self.ctx = desktop.ctx
        self.start, self.fps, self.hz = start, fps, m.hz
        self.anchor = self.step = self.next_tick = 0
        self.audio = Signals(pcm, start, lead, fps)
        self.drop = drop
        self.last = start - 1
        self.loud = None
        self.rest = False
        self.drawn = None
        self.due = 0
        self.history_row = None
        self.passes = Passes(m, desktop, finish.target)
        self.snapshot("init", start, 0)

    def snapshot(self, phase, sample, dt):
        self.audio.read(sample, phase, dt)
        self.desktop.at(sample / RATE)
        until = self.drop - sample / RATE if self.drop is not None else 0
        self.passes.values = {
            **self.audio.values,
            "uDrop": 1 - until / 8 if 0 < until < 8 else 0.0,
            "uTime": (sample - self.start) / RATE,
            "uDt": dt,
            "uStep": max(0, self.step - 1),
            "uKind": 0,
            "uSize": self.m.size,
            "uCount": self.desktop.count,
            "uPointer": (0.0, 0.0, 0.0, 0.0),
            "uPointerInfo": (0.0, 0.0, 0.0),
        }
        for name, array in self.audio.textures.items():
            if name != "uHistory" or self.history_row != self.audio.row:
                self.passes.upload(name, array)
        self.history_row = self.audio.row

    def _steps(self, now, timer, min_due=1):
        if not self.m.lists["step"]:
            return False
        period = RATE // self.hz
        due = (now - self.anchor) // period + 1 - self.next_tick
        if due < min_due:
            return False
        if due > 4:
            self.anchor = now
            self.next_tick = 0
            due = 1
        for _ in range(due):
            self.step += 1
            self.snapshot("step", self.anchor + self.next_tick * period, 1 / self.hz)
            with timer():
                self.passes.run("step")
            self.next_tick += 1
        return True

    def frame(self, frame, measured):
        now = self.start + frame * RATE // self.fps
        queries = []

        def timer():
            if not measured:
                return nullcontext()
            queries.append(self.ctx.query(time=True))
            return queries[-1]

        samples = self.audio.pcm[self.last + 1 : now + 1]
        active = np.flatnonzero((abs(samples) > 7e-5).any(axis=1))
        if active.size:
            self.loud = self.last + 1 + int(active[-1])
        self.last = now
        sound = bool(active.size) or (
            self.loud is not None and now - self.loud <= self.m.settle * RATE
        )
        live = type(self.m.still) is int
        stride = (
            (self.fps * 1000 + self.m.still * 1010 - 1) // (self.m.still * 1010)
            if live
            else 1
        )
        if not sound and not live and frame:
            if self.rest:
                return 0.0
            self.rest = True
            if self.m.still == "keep":
                return 0.0
            with timer():
                self.finish.layer.use()
                self.finish.layer.clear()
            return self.present(measured, queries)
        if not sound and live and frame and frame < self.due:
            if self._steps(now, timer, min_due=3):
                if measured:
                    self.ctx.finish()
                check_context("look.toml:1")
                return sum(q.elapsed for q in queries) / 1e6
            return 0.0
        woke = not frame or self.rest
        if woke:
            self.anchor = now
            self.next_tick = 0
            self.rest = False
        if not frame and self.m.lists["init"]:
            with timer():
                self.passes.run("init")
        self._steps(now, timer)
        dt = (
            (1 if sound or not live else stride) / self.fps
            if woke
            else (now - self.drawn) / RATE
        )
        self.drawn = now
        self.due = frame + (1 if sound or not live else stride)
        self.snapshot("draw", now, dt)
        with timer():
            self.finish.target.use()
            self.finish.target.clear()
            self.passes.run("draw")
            self.finish.draw()
        return self.present(measured, queries)

    def present(self, measured, queries):
        if measured:
            self.ctx.finish()
        else:
            self.ctx.enable_only(0)
            self.finish.present(self.desktop)
        check_context("look.toml:1")
        return sum(q.elapsed for q in queries) / 1e6
