import ctypes as c

import moderngl as gl
from PIL import Image

from device import api, check_context
from glsl import diagnostic, outputs, param_error, preprocess, reflect, storage
from manifest import INPUTS, ROOT, fail


MODES = {"triangles": gl.TRIANGLES, "strip": gl.TRIANGLE_STRIP, "points": gl.POINTS}


class Passes:
    def __init__(self, m, desktop, target):
        ctx = self.ctx = desktop.ctx
        self.m = m
        self.arrays = {
            "uWindows": desktop.windows,
            "uWindowInfo": desktop.info,
            "uAlbum": desktop.album,
        }
        self.textures = {"stage": target.color_attachments[0]}
        self.targets = {}
        self.commands = None
        self.layouts = {}
        self.sources = {}
        self.lists = {}
        cost = 0
        for phase, items in m.lists.items():
            self.lists[phase] = []
            for spec, loc in items:
                program, count = self.compile(spec, phase, loc)
                cost += count * (4 if phase == "step" else 1)
                if cost > 8388608:
                    fail(loc, "frame invocation budget exceeded")
                self.lists[phase].append((spec, program, loc))
        buffers = storage(m, self.layouts, ctx.info["GL_MAX_SHADER_STORAGE_BLOCK_SIZE"])
        self.buffers = {"DrawCounts": ctx.buffer(bytes(128))}
        for name, x in buffers.items():
            self.buffers[name] = ctx.buffer(bytes(x) if type(x) is int else x)
        for name, im in m.images.items():
            try:
                image = im.convert("RGBA").transpose(Image.Transpose.FLIP_TOP_BOTTOM)
                if im.mode == "RGB":
                    image.putalpha(255)
            except (ValueError, OSError) as e:
                fail(m.loc("textures", name), str(e))
            tex = ctx.texture(im.size, 4, image.tobytes())
            tex.build_mipmaps()
            tex.filter = gl.LINEAR_MIPMAP_LINEAR, gl.LINEAR
            self.textures[name] = tex
        for name, (size, fmt, repeat) in m.textures.items():
            if fmt == "depth":
                tex = ctx.depth_texture(size)
                tex.compare_func = "<="
                clear = ctx.framebuffer([], tex)
            else:
                tex = ctx.texture(
                    size,
                    2 if fmt == "rg32f" else 4,
                    dtype={"rgba8": "f1", "rgba16f": "f2"}.get(fmt, "f4"),
                )
                clear = ctx.framebuffer([tex])
            tex.repeat_x = False
            tex.repeat_y = repeat
            tex.filter = gl.LINEAR, gl.LINEAR
            clear.clear(depth=1)
            clear.release()
            self.textures[name] = tex
        for items in self.lists.values():
            for spec, _, loc in items:
                if "frag" in spec:
                    self.target(spec, loc)
                if "indirect" in spec and self.commands is None:
                    self.commands = ctx.buffer(bytes(20))
                    self.limit = ctx.compute_shader(
                        (ROOT / "indirect.comp").read_text()
                    )

    def compile(self, spec, phase, loc):
        shaders = {}
        for k in ("comp", "vert", "frag"):
            if k not in spec:
                continue
            targets = tuple(spec.get("target", ["stage"]))
            key = (spec[k], k, phase, targets)
            if key not in self.sources:
                self.sources[key] = preprocess(self.m, spec[k], k, phase, loc, targets)
            shaders[k] = self.sources[key]

        def build(sources):
            if "comp" in sources:
                return self.ctx.compute_shader(sources["comp"])
            return self.ctx.program(
                vertex_shader=sources.get("vert", (ROOT / "quad.vert").read_text()),
                fragment_shader=sources["frag"],
            )

        try:
            p = build(shaders)
        except gl.Error as e:
            param_error(self.m, str(e), shaders, build)
            fail(loc, diagnostic(self.m.paths, str(e)))
        if "comp" in spec:
            size = (c.c_int * 3)()
            api.glGetProgramiv(p.glo, 0x8267, size)
            if not 1 <= size[0] <= 256 or tuple(size[1:]) != (1, 1):
                fail(loc, "expected local size (1…256,1,1)")
            count = size[0] * spec.get("groups", 1)
        else:
            count = spec.get("vertices", 3) * spec.get("instances", 1)
        for name in p:
            obj = p[name]
            if isinstance(obj, gl.StorageBlock):
                if name not in self.m.buffers and not (
                    name == "DrawCounts" and "comp" in spec
                ):
                    fail(loc, f"unlisted block {name}")
            elif isinstance(obj, gl.Attribute) and not name.startswith("gl_"):
                fail(loc, f"unsupported attribute {name}")
            elif isinstance(obj, gl.Uniform):
                if obj.gl_type == 0x904D:
                    if (
                        "comp" not in spec
                        or name not in self.m.textures
                        or self.m.textures[name][1] not in ("rg32f", "rgba32f")
                    ):
                        fail(loc, f"invalid image {name}")
                elif obj.gl_type in (0x8B5E, 0x8B62):
                    if name in spec.get("target", ["stage"]):
                        fail(loc, f"feedback from {name}")
                    if (
                        name not in self.m.textures
                        and name not in self.m.images
                        and name not in {"uWave", "uGlide", "uBands", "uHistory"}
                        and not (name == "uDetail" and phase == "draw")
                    ):
                        fail(loc, f"unknown texture {name}")
                    if (obj.gl_type == 0x8B62) != (
                        name in self.m.textures and self.m.textures[name][1] == "depth"
                    ):
                        fail(loc, f"wrong sampler type for {name}")
                elif (
                    name not in self.m.params
                    and name not in INPUTS
                    and not (phase == "draw" and name == "uHit")
                ):
                    fail(loc, f"unknown input {name}")
            elif not isinstance(obj, gl.Attribute):
                fail(loc, f"unsupported resource {name}")
        reflect(p, self.m, loc, self.layouts)
        if "frag" in spec:
            colors = sum(
                name == "stage" or self.m.textures[name][1] != "depth"
                for name in spec.get("target", ["stage"])
            )
            outputs(p, colors, loc)
            p.extra = self.ctx.vertex_array(p, [])
        return p, count

    def target(self, spec, loc):
        names = spec.get("target", ["stage"])
        key = tuple(self.textures[n] for n in names)
        if key not in self.targets:
            depth = key[-1] if key[-1].depth else None
            try:
                self.targets[key] = self.ctx.framebuffer(
                    key[:-1] if depth else key, depth
                )
            except gl.Error as e:
                fail(loc, str(e))
        return self.targets[key]

    def upload(self, name, array):
        if name not in self.textures:
            size = (array.shape[-2], array.shape[0] if array.ndim == 3 else 1)
            tex = self.ctx.texture(size, array.shape[-1], dtype="f4")
            tex.repeat_x = tex.repeat_y = False
            self.textures[name] = tex
        self.textures[name].write(array)

    def bind(self, p, spec):
        block = unit = image = 0
        self.values["uKind"] = spec.get("kind", 0)
        for name in p:
            obj = p[name]
            if isinstance(obj, gl.StorageBlock):
                self.buffers[name].bind_to_storage_buffer(block)
                obj.binding = block
                block += 1
            elif isinstance(obj, gl.Uniform):
                if obj.gl_type == 0x904D:
                    self.textures[name].bind_to_image(image, read=False, write=True)
                    obj.value = image
                    image += 1
                elif obj.gl_type in (0x8B5E, 0x8B62):
                    self.textures[name].use(unit)
                    obj.value = unit
                    unit += 1
                elif name in self.arrays:
                    obj.write(self.arrays[name][: obj.array_length])
                else:
                    obj.value = (
                        self.m.params[name]
                        if name in self.m.params
                        else self.values[name]
                    )

    def run(self, phase):
        ctx = self.ctx
        for spec, p, loc in self.lists[phase]:
            if "comp" in spec:
                self.bind(p, spec)
                p.run(spec.get("groups", 1))
                ctx.memory_barrier()
            else:
                target = self.target(spec, loc)
                target.use()
                enabled = gl.DEPTH_TEST if target.depth_attachment else 0
                if enabled:
                    ctx.depth_func = "<"
                    target.depth_mask = True
                if spec.get("clear"):
                    if "stage" not in spec.get("target", ["stage"]):
                        target.clear(depth=1)
                    elif enabled:
                        api.glClear(0x100)
                mode = MODES[spec.get("mode", "triangles")]
                if mode == gl.POINTS:
                    enabled |= gl.PROGRAM_POINT_SIZE
                blend = spec.get("blend", "replace")
                if blend != "replace":
                    enabled |= gl.BLEND
                    ctx.blend_equation = gl.MAX if blend == "max" else gl.FUNC_ADD
                    ctx.blend_func = (
                        gl.ONE,
                        gl.ONE_MINUS_SRC_ALPHA if blend == "over" else gl.ONE,
                    )
                ctx.enable_only(enabled)
                if "indirect" in spec:
                    self.buffers["DrawCounts"].bind_to_storage_buffer(0)
                    self.commands.bind_to_storage_buffer(1)
                    self.limit["slot"].value = spec["indirect"]
                    self.limit["vertices"].value = spec["vertices"]
                    self.limit["instances"].value = spec.get("instances", 1)
                    self.limit.run()
                    ctx.memory_barrier()
                    api.glBindBufferBase(0x90D2, 1, 0)
                self.bind(p, spec)
                if "indirect" in spec:
                    p.extra.render_indirect(self.commands, mode=mode, count=1)
                else:
                    p.extra.render(
                        mode,
                        vertices=spec.get("vertices", 3),
                        instances=spec.get("instances", 1),
                    )
                for a, b in spec.get("swap", []):
                    self.textures[a], self.textures[b] = (
                        self.textures[b],
                        self.textures[a],
                    )
            if (error := ctx.error) != "GL_NO_ERROR":
                if error == "GL_CONTEXT_LOST":
                    fail(loc, "GPU reset, stopped rendering")
                check_context(loc)
                fail(loc, error)
        ctx.blend_equation = gl.FUNC_ADD
