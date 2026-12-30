import io
import math
from pathlib import Path
import re
import stat
import subprocess
import tomllib
import numpy as np

from PIL import Image


ROOT = Path(__file__).parent
EXAMPLES = ROOT.parent / "examples"
MIB = 1 << 20
BUILTINS = {"lab.glsl", "light.glsl"}
FORMATS = {"rgba8": 4, "rgba16f": 8, "rgba32f": 16, "rg32f": 8, "depth": 4}
PHASES = ("init", "step", "draw")
FIELDS = {
    "settle_s",
    "still",
    "hz",
    "scale",
    "finish",
    "glow",
    "params",
    "textures",
    "buffers",
    *PHASES,
}
HEADER = (EXAMPLES / "lab.glsl").read_text()
LIGHT = (EXAMPLES / "light.glsl").read_text()
CONDITIONAL = {"uHit", "uDetail", "uInstances"}
INPUTS = set(re.findall(r"\bu[A-Z]\w*", HEADER)) - CONDITIONAL
RESERVED = {
    "stage",
    "DrawCounts",
    "OTORAMA_DRAW",
    "OTORAMA_COMPUTE",
    "heard",
    "lin",
    "enc",
    "oklab",
    "unlab",
    "blend",
    "gradient",
    "curve",
    "otoramaBand",
    "otoramaSpline",
    *INPUTS,
    *CONDITIONAL,
}


class Invalid(ValueError):
    pass


def fail(where, message):
    raise Invalid(f"{where}: {message}")


def positions(text):
    import tree_sitter as ts
    import tree_sitter_toml

    lines = {}
    counts = {}
    parser = ts.Parser(ts.Language(tree_sitter_toml.language()))

    def visit(node, path):
        if node.type == "comment":
            return
        children = [n for n in node.named_children if n.type != "comment"]
        if node.type in ("pair", "table", "table_array_element"):
            head = children.pop(0)
            parsed = tomllib.loads(head.text.decode() + " = 0")
            while isinstance(parsed, dict):
                key, parsed = next(iter(parsed.items()))
                path = (*path, key)
                lines.setdefault(path, node.start_point.row + 1)
            if node.type == "table_array_element":
                index = counts.get(path, 0)
                counts[path] = index + 1
                path = (*path, index)
        lines.setdefault(path, node.start_point.row + 1)
        if node.type in (
            "document",
            "pair",
            "table",
            "inline_table",
            "table_array_element",
            "array",
        ):
            for i, child in enumerate(children):
                visit(child, (*path, i) if node.type == "array" else path)

    visit(parser.parse(text.encode()).root_node, ())
    return lines


def keys(d, allowed, where):
    if type(d) is not dict:
        fail(where(), "expected a table")
    for k in d:
        if k not in allowed:
            fail(where(k), f"unknown or conflicting key {k}")


def integer(x, loc, lo=1, hi=2147483647):
    if type(x) is not int or not lo <= x <= hi:
        fail(loc, f"expected integer {lo}…{hi}, got {x!r}")
    return x


def number(x, loc, lo=-3.4028234663852886e38, hi=3.4028234663852886e38):
    if type(x) not in (float, int) or not lo <= x <= hi:
        fail(loc, f"expected a finite number in {lo}…{hi}, got {x!r}")
    return float(np.float32(x))


def choice(x, choices, loc):
    if type(x) is not str or x not in choices:
        fail(loc, f"expected one of {', '.join(choices)}, got {x!r}")
    return x


def scaled(size, scale, loc):
    scale = number(scale, loc, 0, 1)
    if not scale:
        fail(loc, "scale must be positive")
    return tuple(max(1, math.floor(np.float32(n) * np.float32(scale))) for n in size)


def dims(x, loc):
    if type(x) is not list or len(x) != 2:
        fail(loc, "expected [width, height]")
    return tuple(integer(n, loc, 1, 8192) for n in x)


def uncomment(text, path):
    lines = text.splitlines()
    i = 0
    while i < len(lines):
        start = i
        while i + 1 < len(lines) and lines[i].endswith("\\"):
            i += 1
        if i != start:
            lines[start] = "".join(s[:-1] for s in lines[start:i]) + lines[i]
            lines[start + 1 : i + 1] = [""] * (i - start)
        i += 1
    text = "".join(s + "\n" for s in lines)
    clean = [""] * len(lines)
    parts = []
    start = pos = skipped = 0
    for token in re.finditer(r"//[^\n]*|/\*.*?\*/|/\*|\n", text, re.DOTALL):
        parts.append(text[pos : token.start()])
        if token[0] == "/*":
            fail(f"{path}:{start + 1}", "unterminated comment")
        if token[0] == "\n":
            clean[start] = "".join(parts)
            parts.clear()
            start += skipped + 1
            skipped = 0
        else:
            parts.append(" ")
            skipped += token[0].count("\n")
        pos = token.end()
    return clean


class Manifest:
    def __init__(self, folder, output, glow=None):
        self.folder = folder
        self.output = output
        if folder.is_symlink():
            fail("look.toml:1", "linked look folders are forbidden")
        self.files = {}
        self.bytes = 0
        self.paths = []
        raw = self.read("look.toml", "look.toml:1", 65536)
        try:
            self.text = raw.decode("utf8")
            d = tomllib.loads(self.text)
        except UnicodeDecodeError as e:
            fail(f"look.toml:{raw[: e.start].count(bytes([10])) + 1}", "invalid UTF-8")
        except RecursionError:
            fail("look.toml:1", "TOML nesting limit exceeded")
        except tomllib.TOMLDecodeError as e:
            m = re.search(r"line (\d+)", str(e))
            fail(f"look.toml:{m[1] if m else len(self.text.splitlines()) or 1}", str(e))
        self.lines = positions(self.text)
        keys(d, FIELDS, self.loc)
        self.settle = number(d.get("settle_s"), self.loc("settle_s"), 0, 10)
        still = d.get("still", "clear")
        if type(still) is int:
            self.still = integer(still, self.loc("still"), 10, 60)
        elif type(still) is str and still in ("keep", "clear"):
            self.still = still
        else:
            fail(
                self.loc("still"),
                f'expected "clear", "keep" or integer 10…60, got {still!r}',
            )
        self.hz = integer(d.get("hz", 60), self.loc("hz"))
        if self.hz not in (60, 120):
            fail(self.loc("hz"), "hz must be 60 or 120")
        self.size = scaled(output, d.get("scale", 1), self.loc("scale"))
        self.finish = choice(
            d.get("finish", "light"), ("light", "srgb"), self.loc("finish")
        )
        if self.finish == "srgb" and "glow" in d:
            fail(self.loc("glow"), "srgb forbids glow")
        self.glow = number(
            d.get("glow", 0.4 if self.finish == "light" else 0), self.loc("glow"), 0, 4
        )
        if glow is not None:
            if self.finish == "srgb":
                fail(self.loc("finish"), "srgb forbids glow")
            self.glow = number(glow, self.loc("glow"), 0, 4)
        inputs = 8 * (4096 + 48 + 48 + 96) + 16 * 192 * 256
        self.memory = 8 * math.prod(self.size) + 4 * math.prod(output) + 128 + inputs
        self.bloom = []
        if self.glow:
            for i in range(1, 7):
                size = tuple(max(1, n >> i) for n in self.size)
                self.bloom.append(size)
                self.memory += 4 * math.prod(size)
        self.params, self.buffers, self.textures, self.images = {}, {}, {}, {}
        self.specs = {}
        names = set(RESERVED)
        declared = []
        for field, limit in (("params", 64), ("buffers", 7), ("textures", 16)):
            table = d.get(field, {})
            if type(table) is not dict or len(table) > limit:
                fail(
                    self.loc(field),
                    f"{field} must be a table with at most {limit} entries",
                )
            for name, x in table.items():
                loc = self.loc(field, name)
                if (
                    name in names
                    or not re.fullmatch(r"[a-zA-Z_]\w*", name, re.ASCII)
                    or name.startswith("gl_")
                    or "__" in name
                ):
                    fail(loc, f"invalid, reserved or duplicate name {name}")
                names.add(name)
                declared.append((name, loc))
                if field == "params":
                    if isinstance(x, str):
                        if not re.fullmatch(r"#[0-9a-fA-F]{6}", x):
                            fail(loc, f'params.{name}: use "#RRGGBB" for colors')
                        self.params[name] = tuple(v / 255 for v in bytes.fromhex(x[1:]))
                    else:
                        self.params[name] = number(x, loc)
                elif field == "buffers":
                    if x == "auto":
                        self.buffers[name] = None
                        continue
                    if isinstance(x, str):
                        if not x.endswith(".bin"):
                            fail(loc, 'expected "auto" or a .bin path')
                        x = self.read(x, loc, 32 * MIB)
                        size = len(x)
                    else:
                        size = integer(x, loc, 1, 32 * MIB)
                    if size == 0 or size % 4:
                        fail(loc, "buffer must be nonempty and word-aligned")
                    self.buffers[name] = x
                    self.memory += size
                else:
                    self.texture(name, x, loc)
        if declared:
            tokens = "".join(f"float {name};\n" for name, _ in declared)
            probe = subprocess.run(
                ["glslangValidator", "--stdin", "-S", "frag"],
                input="#version 430\n" + tokens + "void main(){}\n",
                text=True,
                capture_output=True,
            )
            if probe.returncode:
                line = re.search(r"ERROR: 0:(\d+):", probe.stdout)
                i = int(line[1]) - 2 if line else 0
                name, where = declared[i if 0 <= i < len(declared) else 0]
                fail(where, f"reserved GLSL identifier {name}")
        if max(*output, *self.size) > 8192 or self.memory > 512 * MIB:
            fail(self.loc("textures"), "output exceeds 8192 pixels or 512 MiB")
        self.lists = {}
        for phase in PHASES:
            values = d.get(phase, [{"frag": "main.frag"}] if phase == "draw" else [])
            if type(values) is not list:
                fail(self.loc(phase), f"{phase} must be an array")
            self.lists[phase] = []
            for i, p in enumerate(values):
                loc = self.loc(phase, i)
                self.check(p, phase, i)
                self.lists[phase].append((p, loc))
        if sum(map(len, self.lists.values())) > 32:
            fail(self.loc("draw"), "at most 32 passes")
        if not any(
            "stage" in p.get("target", ["stage"])
            for p, _ in self.lists["draw"]
            if "frag" in p
        ):
            fail(self.loc("draw"), "draw must paint stage")

    def loc(self, *path):
        suffix = ""
        if len(path) > 1 and path[0] in PHASES:
            suffix = f": {path[0]}[{path[1]}]"
        elif len(path) == 1:
            suffix = f": {path[0]}"
        while path and path not in self.lines:
            path = path[:-1]
        return f"look.toml:{self.lines.get(path, 1)}{suffix}"

    def read(self, name, loc, limit=64 * MIB):
        if (
            not isinstance(name, str)
            or not name
            or "\0" in name
            or any(part in ("", ".", "..") for part in name.split("/"))
        ):
            fail(loc, f"expected a relative file path: {name!r}")
        if name in self.files:
            if len(self.files[name]) > limit:
                fail(loc, f"{name} too large")
            return self.files[name]
        try:
            path = self.folder
            for part in Path(name).parts:
                path = path / part
                if path.is_symlink():
                    fail(loc, f"links are forbidden: {name}")
            info = path.stat()
            if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
                fail(loc, f"not a regular unlinked file: {name}")
            if (
                len(self.files) >= 64
                or self.bytes + info.st_size > 64 * MIB
                or info.st_size > limit
            ):
                fail(loc, f"file count or size limit exceeded: {name}")
            data = path.read_bytes()
        except OSError as e:
            fail(loc, f"{name}: {e.strerror}")
        self.files[name] = data
        self.bytes += len(data)
        return data

    def texture(self, name, x, loc):
        if isinstance(x, str):
            if not x.endswith(".png"):
                fail(loc, "expected .png")
            data = self.read(x, loc)
            if (
                data[:8] != b"\x89PNG\r\n\x1a\n"
                or len(data) < 26
                or data[24] != 8
                or data[25] not in (2, 6)
            ):
                fail(loc, f"{x} must be RGB8 or RGBA8 PNG")
            try:
                if max(int.from_bytes(data[i : i + 4], "big") for i in (16, 20)) > 8192:
                    fail(loc, f"{x}: PNG exceeds 8192 pixels")
                im = Image.open(io.BytesIO(data))
                w, h = im.size
                self.images[name] = im
                while True:
                    self.memory += w * h * 4
                    if w == h == 1:
                        break
                    w, h = max(1, w // 2), max(1, h // 2)
            except OSError as e:
                fail(loc, str(e))
            return

        def where(*k):
            return self.loc("textures", name, *k)

        keys(x, {"size", "scale", "min_size", "format", "repeat_y"}, where)
        fmt = choice(x.get("format", "rgba16f"), FORMATS, where("format"))
        if "size" in x:
            if "scale" in x or "min_size" in x:
                fail(where("size"), "size conflicts with scale and min_size")
            size = dims(x["size"], where("size"))
        else:
            size = scaled(self.size, x.get("scale", 1), where("scale"))
            if "min_size" in x:
                minimum = dims(x["min_size"], where("min_size"))
                size = tuple(
                    min(a, max(b, c)) for a, b, c in zip(self.size, size, minimum)
                )
        repeat = x.get("repeat_y", False)
        if type(repeat) is not bool:
            fail(where("repeat_y"), "repeat_y must be boolean")
        self.textures[name] = (size, fmt, repeat)
        sizing = size if "size" in x else (x.get("scale", 1), x.get("min_size"))
        self.specs[name] = (fmt, repeat, sizing)
        self.memory += math.prod(size) * FORMATS[fmt]

    def check(self, p, phase, index):
        def where(*k):
            return self.loc(phase, index, *k)

        loc = where()
        if type(p) is not dict or ("comp" in p) == ("frag" in p):
            fail(loc, "expected exactly one comp or frag")
        for shader in ("comp", "frag", "vert"):
            if shader in p and (
                not isinstance(p[shader], str) or p[shader] in BUILTINS
            ):
                fail(where(shader), f"expected {shader} file path")
        integer(p.get("kind", 0), where("kind"), 0)
        if "comp" in p:
            keys(p, {"comp", "groups", "kind"}, where)
            integer(p.get("groups", 1), where("groups"), 1, 8192)
            return
        fields = {"frag", "kind", "target", "blend", "clear", "swap"}
        if "vert" in p:
            fields.update(("vert", "vertices", "instances", "indirect", "mode"))
            integer(p.get("vertices"), where("vertices"))
            integer(p.get("instances", 1), where("instances"))
            if "indirect" in p:
                integer(p["indirect"], where("indirect"), 0, 31)
            choice(
                p.get("mode", "triangles"),
                ("triangles", "strip", "points"),
                where("mode"),
            )
        keys(p, fields, where)
        choice(
            p.get("blend", "replace"), ("replace", "over", "add", "max"), where("blend")
        )
        if type(p.get("clear", False)) is not bool:
            fail(where("clear"), "clear must be boolean")
        loc = where("target")
        target = p.get("target", ["stage"])
        if (
            type(target) is not list
            or not target
            or not all(
                type(t) is str and (t in self.textures or t == "stage") for t in target
            )
            or len(target) != len(set(target))
        ):
            fail(loc, "invalid target names")
        specs = [
            self.textures[t] if t != "stage" else (self.size, "rgba16f", False)
            for t in target
        ]
        depth = [s[1] == "depth" for s in specs]
        if len({s[0] for s in specs}) != 1 or any(depth[:-1]) or depth.count(False) > 2:
            fail(loc, "expected up to two equal-sized colors then optional depth")
        if "stage" in target and (phase != "draw" or depth.count(False) != 1):
            fail(loc, "stage must be the only color in a draw pass")
        seen = set()
        loc = where("swap")
        if type(p.get("swap", [])) is not list:
            fail(loc, "expected swap pairs")
        for pair in p.get("swap", []):
            if (
                type(pair) is not list
                or len(pair) != 2
                or not all(type(t) is str and t in self.textures for t in pair)
            ):
                fail(loc, "expected writable texture pair")
            a, b = pair
            if a == b or a in seen or b in seen or self.specs[a] != self.specs[b]:
                fail(loc, "swap needs disjoint matching textures")
            seen.update(pair)

    def source(self, name, stage, phase, loc):
        header = ""
        if stage == "comp":
            header += "#define OTORAMA_COMPUTE\n"
        if phase == "draw":
            header += "#define OTORAMA_DRAW\n"
        header += HEADER
        for k, v in self.params.items():
            header += f"uniform {'vec3' if isinstance(v, tuple) else 'float'} {k};\n"
        count = 0
        parts = []
        total = 0

        def emit(text):
            nonlocal total
            total += len(text.encode())
            if total > MIB:
                fail(loc, f"{name}: expanded shader exceeds 1 MiB")
            parts.append(text)

        def expand(path, via, stack):
            nonlocal count
            if path in stack or len(stack) > 8:
                fail(via, f"{loc} {stage}: cycle or excessive include depth at {path}")
            if path not in self.paths:
                self.paths.append(path)
            source_id = self.paths.index(path) + 1
            if path in BUILTINS:
                count += 1
                emit(f"#line 1 {source_id}\n" + header)
                if path == "light.glsl":
                    emit(LIGHT)
                return
            try:
                text = self.read(path, f"{via} ({loc} {stage})", MIB).decode("utf8")
                if "\0" in text:
                    fail(via, f"{loc} {stage}: NUL byte in {path}")
                lines = uncomment(text, path)
            except UnicodeError as e:
                fail(via, str(e))
            if not stack:
                if not lines or not re.fullmatch(
                    r"\s*#version\s+430(?:\s+core)?\s*", lines[0]
                ):
                    fail(f"{path}:1", f"{loc} {stage}: expected #version 430")
                emit(lines[0] + "\n")
            emit(f"#line {1 if stack else 2} {source_id}\n")
            for i, line in enumerate(lines, 1):
                if i == 1 and not stack:
                    continue
                where = f"{path}:{i}"
                m = re.fullmatch(r'\s*#\s*include\s+"([^"]+)"\s*', line)
                if m:
                    expand(m[1], where, stack + [path])
                    emit(f"\n#line {i + 1} {source_id}\n")
                elif re.match(r"\s*#\s*(extension|line|include|version)\b", line):
                    fail(where, f"{loc} {stage}: forbidden directive")
                else:
                    emit(line + "\n")

        expand(name, loc, [])
        if count != 1:
            fail(loc, f"{name}: include exactly one studio header")
        return "".join(parts)
