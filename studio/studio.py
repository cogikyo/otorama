import argparse
from contextlib import contextmanager, nullcontext
import gzip
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

import moderngl as gl
import numpy as np
from PIL import Image, PngImagePlugin

from audio import RATE, decode
from desktop import Desktop
from manifest import EXAMPLES, LIGHT, ROOT, Manifest
from signals import clean
from watch import watch


LOOKS = EXAMPLES / "looks"


class Quad:
    def __init__(self, ctx, name):
        source = (ROOT / "finish" / name).read_text()
        if name == "grade.frag":
            source = source.replace('#include "light.glsl"', LIGHT)
        self.program = ctx.program(
            vertex_shader=(ROOT / "quad.vert").read_text(), fragment_shader=source
        )
        self.vao = ctx.vertex_array(self.program, [])

    def draw(self, target, **textures):
        target.use()
        for unit, (name, texture) in enumerate(textures.items()):
            texture.use(unit)
            self.program[name].value = unit
        self.vao.render(gl.TRIANGLES, vertices=3)


class Finish:
    def __init__(self, ctx, manifest):
        self.ctx = ctx
        self.target = self.image(manifest.size, "f2")
        self.layer = self.image(manifest.output, "f1")
        self.screen = self.image(manifest.output, "f1")
        self.composite = Quad(ctx, "composite.frag")
        self.grade = Quad(ctx, "grade.frag")
        self.grade.program["gain"].value = manifest.glow
        self.grade.program["srgb"].value = manifest.finish == "srgb"
        self.levels = []
        if manifest.glow:
            self.down = Quad(ctx, "down.frag")
            self.up = Quad(ctx, "up.frag")
            for i in range(1, 7):
                size = tuple(max(1, n >> i) for n in manifest.size)
                self.levels.append(
                    (self.image(size), self.image(size) if i < 6 else None)
                )

    def image(self, size, dtype=None):
        if dtype:
            tex = self.ctx.texture(size, 4, dtype=dtype)
        else:
            tex = self.ctx.texture(size, 3, dtype="f2", internal_format=0x8C3A)
        tex.repeat_x = tex.repeat_y = False
        return self.ctx.framebuffer([tex])

    def draw(self):
        self.ctx.enable_only(0)
        light = src = self.target.color_attachments[0]
        for down, _ in self.levels:
            self.down.program["first"].value = src is light
            self.down.draw(down, src=src)
            src = down.color_attachments[0]
        for down, up in reversed(self.levels[:-1]):
            self.up.draw(up, src=src, base=down.color_attachments[0])
            src = up.color_attachments[0]
        self.grade.draw(self.layer, src=light, bloom=src)

    def present(self, desktop):
        self.composite.draw(
            self.screen, src=self.layer.color_attachments[0], uWall=desktop.wall
        )
        desktop.overlay(self.screen)


@contextmanager
def encoder(output, size, fps, samples, tail):
    w, h = size
    with os.fdopen(os.memfd_create("song"), "w+b") as file:
        file.write(samples)
        file.truncate(samples.nbytes + tail * 2 * 4)
        file.seek(0)
        fd = file.fileno()
        cmd = [
            "ffmpeg",
            "-nostdin",
            "-v",
            "error",
            "-y",
            "-f",
            "rawvideo",
            "-pix_fmt",
            "rgba",
            "-s",
            f"{w}x{h}",
            "-r",
            str(fps),
            "-i",
            "-",
            "-f",
            "f32le",
            "-ac",
            "2",
            "-ar",
            str(RATE),
            "-i",
            f"/proc/self/fd/{fd}",
            "-filter_threads",
            "4",
            "-vf",
            "vflip,setparams=color_primaries=bt709:color_trc=iec61966-2-1,"
            "scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p",
            "-c:v",
            "libx264",
            "-threads",
            "4",
            "-preset",
            "ultrafast",
            "-crf",
            "14",
            "-c:a",
            "aac",
            "-b:a",
            "192k",
            "-movflags",
            "+faststart",
            str(output),
        ]
        with subprocess.Popen(cmd, stdin=subprocess.PIPE, pass_fds=(fd,)) as proc:
            yield proc.stdin
        if proc.returncode:
            raise subprocess.CalledProcessError(proc.returncode, cmd)


class Sheet:
    def __init__(self, size, frames):
        self.size = size
        self.indices = np.linspace(0, frames - 1, min(frames, 12), dtype=int).tolist()
        self.cols = min(frames, 3)
        self.w = min(size[0], 480)
        self.h = max(1, round(self.w * size[1] / size[0]))
        rows = (len(self.indices) + self.cols - 1) // self.cols
        self.image = Image.new("RGB", (self.w * self.cols, self.h * rows))

    def add(self, frame, pixels):
        if frame not in self.indices:
            return
        i = self.indices.index(frame)
        im = Image.frombytes("RGB", self.size, pixels, "raw", "RGBX")
        im = im.resize((self.w, self.h), Image.Resampling.LANCZOS, reducing_gap=3)
        im = im.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
        self.image.paste(im, (self.w * (i % self.cols), self.h * (i // self.cols)))

    def save(self, path):
        info = PngImagePlugin.PngInfo()
        info.add(b"sRGB", b"\x00")
        self.image.save(path, pnginfo=info)


def measure(stage, frames):
    timing, times = [], []
    stage.ctx.finish()
    for frame in range(frames):
        if times:
            delay = times[-1] + 1 / stage.fps - time.monotonic()
            if delay > 0:
                time.sleep(delay)
        times.append(time.monotonic())
        timing.append(stage.frame(frame, measured=True))
    warmup = min(22, frames // 4)
    return {
        "timing_hz": stage.fps,
        "timing_frames": frames,
        "warmup_frames": warmup,
        "interval_ms": (np.diff(times) * 1000).tolist(),
        "gpu_ms": timing,
        "median_ms": float(np.median(timing[warmup:])),
        "p95_ms": float(np.percentile(timing[warmup:], 95)),
    }


def movie(player, out, frames, samples, tail):
    screen = player.finish.screen
    sheet = Sheet(screen.size, frames)
    digest = hashlib.blake2b(digest_size=16)
    with encoder(f"{out}.mp4", screen.size, player.fps, samples, tail) as video:
        for frame in range(frames):
            player.frame(frame, measured=False)
            pixels = screen.read(components=4)
            digest.update(pixels)
            sheet.add(frame, pixels)
            video.write(pixels)
    sheet.save(f"{out}.png")
    print(f"{out}.mp4  {frames} frames", flush=True)
    return {"sheet_frames": sheet.indices, "pixels_blake2b_128": digest.hexdigest()}


def render(args):
    from device import device
    from player import Player

    manifest = Manifest(args.look, args.size, args.glow)
    pcm = decode(args.song)
    if args.start >= len(pcm) / RATE:
        raise ValueError(
            f"--start {args.start:g} is outside the song. Choose a time before {len(pcm) / RATE:g} seconds."
        )
    start = math.floor(args.start * RATE)
    end = len(pcm)
    if args.length is not None:
        end = min(end, start + math.floor(args.length * RATE))
    if not 0 <= start < end:
        raise ValueError("Clip must include audio within the song")
    ahead = math.floor(args.ahead * RATE / 1000)
    tail = math.floor(args.tail * RATE)
    duration = end - start + tail
    pcm = clean(pcm[:end] if tail else pcm)
    ctx, node = device(args.render_node)
    print(ctx.info["GL_RENDERER"], f"on {node}" if node else "", flush=True)
    mockups = not args.no_mockups and not args.paced
    desktop = Desktop(ctx, args.windows, args.cover, mockups, args.wallpaper)

    def player(fps, dump=None):
        ctx.enable_only(0)
        return Player(
            manifest, Finish(ctx, manifest), desktop, start, pcm, ahead, fps, dump
        )

    out = args.out
    fps = 60 if args.paced else args.fps
    frames = (duration * fps + RATE - 1) // RATE
    result = {
        "look": str(args.look),
        "song": str(args.song.resolve()),
        "start": start / RATE,
        "length": duration / RATE,
        "tail": tail / RATE,
        "ahead_ms": ahead * 1000 / RATE,
        "finish": manifest.finish,
        "glow": manifest.glow,
        "size": args.size,
        "windows": args.windows,
        "wallpaper": desktop.wallpaper,
        "gl": ctx.info["GL_VERSION"],
        "renderer": ctx.info["GL_RENDERER"],
        "node": str(node) if node else None,
        "frames": frames,
        "fps": fps,
        "simulation_hz": manifest.hz,
        "mockups": mockups,
    }
    if not args.paced:
        file = nullcontext()
        if args.dump_inputs:
            path = args.dump_inputs
            path.parent.mkdir(exist_ok=True, parents=True)
            file = (
                gzip.open(path, "wt", compresslevel=1)
                if path.suffix == ".gz"
                else path.open("w")
            )
        with file as dump:
            result.update(movie(player(fps, dump), out, frames, pcm[start:end], tail))
    if not args.video_only:
        result.update(measure(player(60), (duration * 60 + RATE - 1) // RATE))
        print(
            f"{out}.json  GPU paced 60 Hz: {result['median_ms']:.3f} ms median, {result['p95_ms']:.3f} ms p95"
        )
    Path(f"{out}.json").write_text(json.dumps(result, indent=2) + "\n")


def main():
    if sys.argv[1:2] == ["new"]:
        if (
            len(sys.argv) != 3
            or sys.argv[2] in ("", ".", "..", "new")
            or sys.argv[2].startswith("-")
            or "/" in sys.argv[2]
        ):
            sys.exit("usage: render new NAME (use a folder name, not a path)")
        folder = LOOKS / sys.argv[2]
        try:
            shutil.copytree(LOOKS / "line", folder)
        except FileExistsError:
            sys.exit(
                f"A look called '{folder.name}' already exists. Choose another name."
            )
        print(folder / "look.toml")
        return
    p = argparse.ArgumentParser(
        prog="render",
        description="Preview a look with a song, or use 'render new NAME' to start one.",
        allow_abbrev=False,
    )
    p.add_argument("look", help="name under examples/looks or path to a look folder")
    p.add_argument("song", type=Path)
    p.add_argument(
        "--watch", action="store_true", help="render a short preview on each save"
    )
    p.add_argument("--size", metavar="WIDTHxHEIGHT")
    p.add_argument("--fps", type=int)
    p.add_argument(
        "--windows", default="tiled", help="tiled, empty or a timeline JSON file"
    )
    p.add_argument("--wallpaper", help="dark, light or a path to an image")
    p.add_argument(
        "--no-mockups",
        action="store_true",
        help="pass window positions without drawing windows",
    )
    p.add_argument("--cover", type=Path, help="take the album colors from this image")
    p.add_argument("--glow", type=float, help="override bloom gain for a light finish")
    p.add_argument("--start", type=float, default=0, metavar="S")
    p.add_argument("--length", type=float, metavar="S")
    p.add_argument(
        "--ahead",
        type=float,
        default=0,
        metavar="MS",
        help="audio lead in milliseconds (0–750)",
    )
    p.add_argument(
        "--tail", type=float, default=0, metavar="S", help="append silence in seconds"
    )
    p.add_argument(
        "--render-node", type=Path, help="select a GPU by its /dev/dri/renderD* path"
    )
    mode = p.add_mutually_exclusive_group()
    mode.add_argument(
        "--paced", action="store_true", help="measure at 60 Hz without encoding"
    )
    mode.add_argument(
        "--video-only", action="store_true", help="skip the paced timing pass"
    )
    p.add_argument("--out", type=Path, help="output stem (default: out/LOOK)")
    p.add_argument(
        "--dump-inputs",
        type=Path,
        metavar="FILE",
        help="record shader inputs as JSON lines (.gz to compress)",
    )
    args = p.parse_args()
    if sum([args.watch, args.paced, args.dump_inputs is not None]) > 1:
        p.error("--watch, --paced and --dump-inputs cannot be combined")
    if args.watch and args.length is None:
        args.length = 3
    if args.fps is None:
        args.fps = 30 if args.watch else 60
    size = args.size or ("960x540" if args.watch else "3840x2160")
    try:
        args.size = tuple(map(int, size.split("x")))
    except ValueError:
        p.error("use WIDTHxHEIGHT for --size")
    if len(args.size) != 2 or any(n <= 0 or n % 2 for n in args.size) or args.fps <= 0:
        p.error("use even positive dimensions and a positive fps")
    if not 0 <= args.ahead <= 750:
        p.error("use 0 to 750 ms ahead")
    if any(not math.isfinite(x) or x < 0 for x in (args.start, args.tail)) or (
        args.length is not None and (not math.isfinite(args.length) or args.length <= 0)
    ):
        p.error("use a positive length and a nonnegative start and tail in seconds")
    if not shutil.which("ffmpeg"):
        sys.exit("Install ffmpeg with libx264 and AAC support to render a preview.")
    if not shutil.which("glslangValidator"):
        sys.exit("Install glslangValidator (glslang tools) to check shaders.")
    if not args.song.is_file():
        p.error(f"song not found: {args.song}")
    args.look = Path(args.look).absolute() if "/" in args.look else LOOKS / args.look
    if not (args.look / "look.toml").is_file():
        p.error(f"no look.toml in {args.look}; use 'render new NAME' to start a look")
    args.out = args.out or Path("out") / args.look.name
    args.out.parent.mkdir(parents=True, exist_ok=True)
    if args.watch:
        watch(args)
    else:
        render(args)


if __name__ == "__main__":
    try:
        main()
    except (
        OSError,
        ValueError,
        RuntimeError,
        gl.Error,
        subprocess.CalledProcessError,
    ) as error:
        sys.exit(str(error))
