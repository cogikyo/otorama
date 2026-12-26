import os
from pathlib import Path
import signal
import subprocess
import sys
from tempfile import TemporaryDirectory
import time


def watch(args):
    folder = args.look
    out = args.out.absolute()
    outputs = [Path(f"{out}.{ext}") for ext in ("mp4", "png", "json")]

    def snapshot():
        files = {}
        for path in folder.rglob("*"):
            if path in outputs or path.is_relative_to(scratch):
                continue
            try:
                info = path.lstat()
            except FileNotFoundError:
                continue
            if not path.is_dir():
                files[path] = info.st_ino, info.st_mtime_ns, info.st_size
        return files

    def stop(*_):
        raise KeyboardInterrupt

    signal.signal(signal.SIGTERM, stop)
    current = None
    with TemporaryDirectory(dir=out.parent) as scratch:
        stem = Path(scratch) / "preview"
        options = [arg for arg in sys.argv[1:] if arg != "--watch"]
        cmd = [
            sys.executable,
            str(Path(__file__).with_name("studio.py")),
            *options,
            "--size",
            f"{args.size[0]}x{args.size[1]}",
            "--length",
            str(args.length),
            "--fps",
            str(args.fps),
            "--video-only",
            "--out",
            str(stem),
        ]
        try:
            while True:
                revision = snapshot()
                time.sleep(0.14)
                if revision == current or revision != snapshot():
                    continue
                proc = subprocess.Popen(cmd, start_new_session=True)
                try:
                    result = proc.wait()
                finally:
                    if proc.poll() is None:
                        os.killpg(proc.pid, signal.SIGTERM)
                        proc.wait()
                if revision != snapshot():
                    continue
                if not result:
                    for path in outputs:
                        os.replace(Path(f"{stem}{path.suffix}"), path)
                    print(f"Preview: {out}.mp4", flush=True)
                elif current is None:
                    raise SystemExit(result)
                else:
                    print("Kept previous preview.", flush=True)
                current = revision
        except KeyboardInterrupt:
            return
