import ctypes as c
import re
import subprocess

import moderngl as gl

from device import api
from manifest import BUILTINS, MIB, fail


DIRECTIVE = re.compile(r"^#line\s+(\d+)(?:\s+(\d+))?")
BLOCK = re.compile(r"\bbuffer\s+(\w+)\s*\{")
UNIFORM = re.compile(
    r"\buniform\s+(?:(?:lowp|mediump|highp|writeonly|readonly|restrict|coherent|volatile)\s+)*(\w+)\s+([^;{]+);"
)


def diagnostic(paths, message):
    def show(m):
        i = int(m[1])
        return (paths[i - 1] if 1 <= i <= len(paths) else str(i)) + ":" + m[2]

    return re.sub(r"(?m)(?<!\w)(\d+):(\d+)", show, message)


def param_error(m, message, shaders, build):
    site = re.search(r"(?m)^(\d+):(\d+)(?:\(\d+\))?: error", message)
    if not site or not 1 <= int(site[1]) <= len(m.paths):
        return
    path = m.paths[int(site[1]) - 1]
    line = int(site[2])
    if path not in m.files:
        return
    lines = m.files[path].decode().splitlines()
    if not 1 <= line <= len(lines):
        return
    for name in dict.fromkeys(re.findall(r"\b\w+\b", lines[line - 1])):
        if name not in m.params:
            continue
        if isinstance(m.params[name], tuple):
            old, new, expected = "vec3", "float", "a number"
        else:
            old, new, expected = "float", "vec3", "a color in #RRGGBB format"
        changed = {
            k: src.replace(f"uniform {old} {name};", f"uniform {new} {name};")
            for k, src in shaders.items()
        }
        try:
            build(changed).release()
        except gl.Error:
            continue
        fail(m.loc("params", name), f"params.{name}: {path}:{line} expects {expected}")


def preprocess(m, path, stage, phase, loc, targets):
    source = m.source(path, stage, phase, loc)
    result = subprocess.run(
        ["glslangValidator", "--stdin", "-S", stage, "-E"],
        input=source,
        text=True,
        capture_output=True,
    )
    if result.returncode:
        fail(loc, f"{stage} {diagnostic(m.paths, result.stderr + result.stdout)}")
    lines = []
    origins = []
    name = path
    line = 1
    for text in result.stdout.splitlines(keepends=True):
        directive = DIRECTIVE.match(text)
        if directive:
            line = int(directive[1])
            if directive[2]:
                if not 1 <= int(directive[2]) <= len(m.paths):
                    fail(loc, f"{stage} {path}:1: invalid source id")
                name = m.paths[int(directive[2]) - 1]
        else:
            if text.startswith("#extension"):
                fail(loc, f"{stage} {name}:{line}: forbidden extension")
            line += 1
        origins.append((name, line - 1))
        lines.append(text)
    src = "".join(lines)

    def origin(offset):
        return origins[src.count("\n", 0, offset)]

    def error(offset, why):
        file, n = origin(offset)
        fail(loc, f"{stage} {file}:{n}: {why}")

    def prefix(offset):
        start = max(src.rfind(k, 0, offset) for k in ";{}")
        return src[start + 1 : offset]

    edits = []
    if phase != "draw":
        signal = re.search(r"\b(?:uHit|uDetail)\b", src)
        if signal:
            error(signal.start(), "uHit and uDetail only work in draw passes")
    if stage == "vert":
        attr = re.search(
            r"(?:^|[;}])\s*(?:#line[^\n]*\s*)*(?:layout\s*\([^)]*\)\s*)*(in)\s+\w+\s+\w+\s*(?:\[|;|,)",
            src,
            re.MULTILINE,
        )
        if attr:
            error(attr.start(1), "vertex attributes are not supported")
    block = re.search(r"\buniform\s+\w+\s*\{", src)
    if block:
        error(block.start(), "uniform blocks are not supported")
    for match in BLOCK.finditer(src):
        i = match.start()
        if origin(i)[0] in BUILTINS:
            continue
        if match[1] not in m.buffers:
            error(i, f"unlisted block {match[1]}")
        modifiers = prefix(i)
        if not re.search(r"layout\s*\([^)]*\bstd430\b", modifiers):
            error(i, "storage blocks must use std430")
        if stage != "comp" and not re.search(r"\breadonly\b", modifiers):
            edits.append(i)
    for match in UNIFORM.finditer(src):
        i = match.start()
        if origin(i)[0] in BUILTINS:
            continue
        for name in map(str.strip, match[2].split(",")):
            if name not in m.textures and name not in m.images:
                error(i, f"unlisted uniform {name}")
            if name in targets:
                error(i, f"feedback from attachment {name}")
            fmt = m.textures[name][1] if name in m.textures else "png"
            if match[1] == "image2D":
                modifiers = prefix(i) + match[0]
                if (
                    stage != "comp"
                    or fmt not in ("rgba32f", "rg32f")
                    or not re.search(r"\bwriteonly\b", modifiers)
                    or not re.search(rf"layout\s*\([^)]*\b{fmt}\b", modifiers)
                ):
                    error(i, f"{name} requires a matching writeonly compute image")
            elif match[1] != ("sampler2DShadow" if fmt == "depth" else "sampler2D"):
                error(i, f"invalid sampler type for {name}")
    for i in reversed(edits):
        src = src[:i] + "readonly " + src[i:]
    return src


def properties(program, interface, index, props):
    n = len(props)
    request = (c.c_uint * n)(*props)
    result = (c.c_int * n)()
    api.glGetProgramResourceiv(program, interface, index, n, request, n, None, result)
    return tuple(result)


def field_end(info):
    typ, num, offset, stride, matrix, row_major, outer, outer_stride = info
    extra = (num - 1) * stride + (outer - 1) * outer_stride
    width = (
        8 if typ == 0x140A or 0x8FFC <= typ <= 0x8FFE or 0x8F46 <= typ <= 0x8F4E else 4
    )
    if matrix:
        if 0x8B5A <= typ <= 0x8B5C:
            cols = rows = typ - 0x8B5A + 2
        elif 0x8F46 <= typ <= 0x8F48:
            cols = rows = typ - 0x8F46 + 2
        else:
            start = 0x8B65 if typ < 0x8F00 else 0x8F49
            cols, rows = ((2, 3), (2, 4), (3, 2), (3, 4), (4, 2), (4, 3))[typ - start]
        if row_major:
            cols, rows = rows, cols
        return offset + extra + (cols - 1) * matrix + rows * width
    count = 1
    for base in (0x8B50, 0x8B53, 0x8B57, 0x8DC6, 0x8FFC):
        if base <= typ <= base + 2:
            count = typ - base + 2
    return offset + extra + count * width


def reflect(p, m, loc, layouts):
    count = c.c_int()
    api.glGetProgramInterfaceiv(p.glo, 0x92E5, 0x92F5, c.byref(count))
    members = {}
    for i in range(count.value):
        field = properties(
            p.glo,
            0x92E5,
            i,
            (0x92FA, 0x92FB, 0x92FC, 0x92FD, 0x92FE, 0x92FF, 0x9300, 0x930C, 0x930D),
        )
        members.setdefault(field[3], []).append(field)
    for name in m.buffers:
        if name not in p:
            continue
        fields = members.get(p[name].index, [])
        layout = sorted(f[:3] + f[4:] for f in fields)
        if layouts.setdefault(name, layout) != layout:
            fail(loc, f"storage layout of {name} differs between passes")


def storage(m, layouts, limit):
    buffers = m.buffers.copy()
    memory = m.memory
    for name, data in buffers.items():
        loc = m.loc("buffers", name)
        fields = layouts.get(name, [])
        tail = min((f[2] for f in fields if not f[1] or not f[-2]), default=None)
        needed = max((field_end(f) for f in fields if f[1] and f[-2]), default=0)
        if data is None:
            if tail is not None:
                fail(loc, f"{name} has an unsized array; specify bytes")
            if not needed:
                fail(loc, f"{name} has no active fixed fields")
            buffers[name] = size = needed
            memory += size
        else:
            size = data if type(data) is int else len(data)
            if size < needed:
                fail(loc, f"{name} needs {needed} bytes, declared {size}")
            if tail is not None and size < tail:
                fail(loc, f"{name} tail starts beyond declared storage")
        if size > min(limit, 32 * MIB):
            fail(loc, f"{name} exceeds storage block limit")
        if memory > 512 * MIB:
            fail(loc, "output exceeds 512 MiB")
    return buffers


def outputs(p, colors, loc):
    count = c.c_int()
    api.glGetProgramInterfaceiv(p.glo, 0x92E4, 0x92F5, c.byref(count))
    for index in range(count.value):
        typ, n, slot = properties(p.glo, 0x92E4, index, (0x92FA, 0x92FB, 0x930E))
        if slot < 0:
            continue
        if slot + n > colors or typ not in (0x1406, 0x8B50, 0x8B51, 0x8B52):
            fail(loc, f"fragment output at location {slot} does not match target")
