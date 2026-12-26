from bisect import bisect_right
import json
from pathlib import Path
import re
import sys

import moderngl as gl
import numpy as np
from PIL import Image, ImageDraw, ImageFont

from manifest import ROOT, fail

BACKGROUNDS = {"dark": "#0d1017", "light": "#f1efe9"}
ALBUM = ["#11152d", "#455ab6", "#55b4b0", "#f29372", "#ffe0bb"]


def lightness(rgb):
    c = rgb.astype("f8")
    r, g, b = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).T
    lms = [
        0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b,
        0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b,
        0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b,
    ]
    return np.array([0.2104542553, 0.7936177850, -0.0040720468]) @ np.cbrt(lms)


def palette(colors, cover, path):
    if not isinstance(colors, list) or len(colors) != 5:
        fail(f"{path}: album", "expected five #RRGGBB colors")
    for i, color in enumerate(colors):
        if not isinstance(color, str) or not re.fullmatch(r"#[a-fA-F0-9]{6}", color):
            fail(f"{path}: album[{i}]", f"expected #RRGGBB, got {color!r}")
    if cover:
        image = Image.open(cover).convert("RGB")
        image.thumbnail((192, 192))
        swatches = image.quantize(5).convert("RGB").getcolors()
        samples = [color for _, color in sorted(swatches, reverse=True)]
        rgb = np.array((samples * 5)[:5], "f4") / 255
    else:
        rgb = np.array([list(bytes.fromhex(c[1:])) for c in colors], "f4") / 255
    return rgb[lightness(rgb).argsort(stable=True)]


def mockup(kind, w, h):
    image = Image.new("RGB", (w, h), "#0d0f1b")
    draw = ImageDraw.Draw(image)
    font = ImageFont.load_default(size=26)
    if kind == "scope":
        draw.text((78, 54), "Hann window response", "#d3d3ed", font)
        for i, (n, color) in enumerate(((4096, "#7cc5ef"), (1024, "#b29ae8"))):
            y = 180 + i * h // 2
            height = h // 2 - 240
            draw.text((78, y - 60), f"{n} samples", "#7b7fb0", font)
            for j in range(5):
                yy = y + j * height / 4
                draw.line((148, yy, w - 76, yy), "#343852", 2)
            db = np.fft.rfft(np.hanning(n), 48000)
            db = 20 * np.log10(np.maximum(abs(db / db[0]), 1e-6))
            freq = np.linspace(0, 200, w - 224)
            values = np.interp(freq, np.arange(len(db)), db).clip(-96, 0)
            draw.line(
                [(148 + j, y - z * height / 96) for j, z in enumerate(values)], color, 4
            )
    else:
        if kind == "editor":
            draw.rectangle((0, 0, w, 63), "#181b2c")
            draw.rectangle((0, h - 58, w, h), "#30345a")
            draw.text((50, 12), "audio.py", "#d3d3ed", font)
        else:
            draw.text((50, 24), "$ head -n 12 audio.py", "#50dec8", font)
        lines = (ROOT / "audio.py").read_text().splitlines()
        for i, line in enumerate(lines if kind == "editor" else lines[:12]):
            y = 88 + i * 37
            if y > h - 103:
                break
            if kind == "editor":
                draw.text((32, y), str(i + 1), "#7b7fb0", font)
            draw.text((112, y), line, "#aeb9f8", font)
    return image


def image_texture(ctx, image):
    image = image.convert("RGB").transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    tex = ctx.texture(image.size, 3, image.tobytes(), alignment=1)
    tex.repeat_x = tex.repeat_y = False
    tex.build_mipmaps()
    return tex


def finite(value):
    return type(value) in (int, float) and abs(value) <= sys.float_info.max


def keyframes(keys, where):
    if not isinstance(keys, list) or not keys:
        fail(where, "expected a nonempty array of keyframes")
    for i, key in enumerate(keys):
        loc = f"{where}[{i}]"
        if not isinstance(key, list) or not key or not finite(key[0]):
            fail(loc, "expected a keyframe with a finite time")
        if i and key[0] <= keys[i - 1][0]:
            fail(loc, "keyframe times must increase")
        yield loc, key


def tracks(data, path):
    def track(name, default):
        keys = data.get(name, [[0, default]])
        for loc, key in keyframes(keys, f"{path}: {name}"):
            if len(key) != 2:
                fail(loc, "expected [time, value]")
        if keys[0][0] != 0:
            fail(f"{path}: {name}[0]", "expected a keyframe at time 0")
        return keys

    workspace = track("workspace", 1)
    special = track("special", None)
    focus = track("focus", 0)
    items = data.get("windows", [])
    if not isinstance(items, list):
        fail(f"{path}: windows", "expected an array")
    seen = set()
    for i, item in enumerate(items):
        where = f"{path}: windows[{i}]"
        if not isinstance(item, dict):
            fail(where, "expected a window object")
        id_ = item.get("id")
        if type(id_) is not int or not 1 <= id_ <= 16777215 or id_ in seen:
            fail(f"{where}.id", "expected a unique integer in 1…16777215")
        seen.add(id_)
        for loc, key in keyframes(item.get("keys"), f"{where}.keys"):
            if len(key) not in (5, 6) or not all(map(finite, key[1:])):
                fail(loc, "expected time, x, y, width, height and optional opacity")
            if len(key) == 5:
                key.append(1)
        if "workspace" not in item and not item.get("pinned"):
            fail(where, "expected workspace or pinned")
    return workspace, special, focus, items


def state(keys, t):
    return keys[bisect_right(keys, t, key=lambda k: k[0]) - 1][1]


def bounds(keys, t):
    i = bisect_right(keys, t, key=lambda k: k[0])
    if not i:
        return (0, 0, 0, 0, 0)
    a = keys[i - 1]
    if i == len(keys):
        return a[1:]
    b = keys[i]
    u = (t - a[0]) / (b[0] - a[0])
    u *= u * (3 - 2 * u)
    return [x + u * (y - x) for x, y in zip(a[1:], b[1:], strict=True)]


class Desktop:
    def __init__(self, ctx, timeline, cover, enabled, wallpaper):
        self.ctx = ctx
        path = ROOT / "tiled.json" if timeline == "tiled" else Path(timeline)
        try:
            data = {} if timeline == "empty" else json.loads(path.read_text())
        except json.JSONDecodeError as error:
            raise ValueError(
                f"{path}:{error.lineno}:{error.colno}: {error.msg}"
            ) from error
        if not isinstance(data, dict):
            fail(path, "expected a JSON object")
        self.workspaces, self.special, self.focus, self.items = tracks(data, path)
        self.album = palette(data.get("album", ALBUM), cover, path)
        self.wallpaper = wallpaper or data.get("wallpaper", "dark")
        if self.wallpaper in BACKGROUNDS:
            image = Image.new("RGB", (1, 1), BACKGROUNDS[self.wallpaper])
        else:
            image = Image.open(wallpaper or path.parent / self.wallpaper)
        self.wall = image_texture(ctx, image)
        self.windows = np.zeros((16, 4), "f4")
        self.info = np.zeros((16, 3), "f4")
        self.skins = {}
        if enabled and self.items:
            self.program = ctx.program(
                vertex_shader=(ROOT / "window.vert").read_text(),
                fragment_shader=(ROOT / "window.frag").read_text(),
            )
            self.vao = ctx.vertex_array(self.program, [])
            for item in self.items:
                k = max(item["keys"], key=lambda k: k[3] * k[4])
                w, h = map(round, k[3:5])
                w, h = max(256, min(3840, w)), max(360, min(2160, h))
                skin = mockup(item.get("kind", "terminal"), w, h)
                self.skins[item["id"]] = image_texture(ctx, skin)

    def at(self, t):
        workspaces = state(self.workspaces, t), state(self.special, t)
        active = state(self.focus, t)
        self.windows.fill(0)
        self.info.fill(0)
        visible = []
        for item in self.items:
            if not item.get("pinned") and item["workspace"] not in workspaces:
                continue
            x, y, w, h, a = bounds(item["keys"], t)
            w, h = min(3840, x + w) - max(0, x), min(2160, y + h) - max(0, y)
            if w <= 0 or h <= 0 or a <= 0:
                continue
            id_ = item["id"]
            rect = max(0, x) / 3840, 1 - (max(0, y) + h) / 2160, w / 3840, h / 2160
            visible.append((id_ != active, -w * h, id_, rect, min(1, a)))
        selected = sorted(visible)[:16]
        self.count = len(selected)
        for i, (_, _, id_, rect, alpha) in enumerate(
            sorted(selected, key=lambda w: w[2])
        ):
            self.windows[i] = rect
            self.info[i] = id_, alpha, id_ == active

    def overlay(self, target):
        if not self.skins or not self.count:
            return
        self.ctx.enable_only(gl.BLEND)
        self.ctx.blend_func = gl.ONE, gl.ONE_MINUS_SRC_ALPHA
        target.use()
        self.program["size"].value = target.size
        for i in range(self.count):
            id_, opacity, focus = self.info[i]
            self.program["rect"].value = tuple(self.windows[i])
            self.program["fade"].value = float(opacity)
            self.program["focus"].value = float(focus)
            self.skins[int(id_)].use(0)
            self.vao.render(gl.TRIANGLE_STRIP, vertices=4)
