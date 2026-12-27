# Otorama look studio

Preview a [look](../docs/looks.md) with a song file, without running Otorama or changing your desktop.
On Linux you need [uv](https://docs.astral.sh/uv/), FFmpeg with libx264 and AAC, `glslangValidator` and a GPU with EGL and robust OpenGL 4.3 access.
`uv` supplies Python and the studio packages. Otorama itself doesn't use them.

From the repository root, replace `song.flac` with any song FFmpeg can read:

```bash
./studio/render new my-look
./studio/render my-look song.flac --watch
```

`new` copies [line](../examples/looks/line/) to `examples/looks/my-look/`, beside the other looks for the example scenes.
When you see `Preview:`, open `out/my-look.mp4`.
Save a change in the look folder, then reopen the video when the next preview finishes.
A bad edit leaves the last good preview in place. Press Ctrl+C to stop.
To change options such as `--size` or `--tail`, stop the preview and restart it with the new options.

## Choose the preview

`--watch` renders three seconds at 960×540 and 30 fps.
For a single clip, give a look name or a path to a folder with `look.toml`:

```bash
./studio/render corona song.flac --start 0 --length 5 --size 1920x1080 --video-only
```

- `--tail 3` adds three seconds of silence to check how the look comes to rest.
- `--ahead 381` lets the look hear 381 ms ahead of playback (default 0, maximum 750).
- `--drop 12` previews [uDrop](../docs/look-format.md#sound) at 12 seconds into the song, independent of `--start`.
  - The studio assumes a known drop and never reads or writes song memory.
- `--windows empty` removes the moving windows. `--no-mockups` hides them but keeps their positions.
- `--wallpaper light` replaces the dark background. You can also give an image path.
- `--cover art.jpg` takes five [album colors](../docs/look-format.md#album-colors) from an image, darkest first.
- `--render-node /dev/dri/renderD128` selects a GPU instead of the first usable one.

Without `--watch`, the default is the whole song at 3840×2160 and 60 fps, then a separate 60 Hz replay to measure GPU time.
`--video-only` skips the replay. `--paced` measures without encoding.
`--out path/name` changes the file stem for the MP4, PNG contact sheet and JSON report. Each run replaces its outputs.

## Check on the desktop

The studio uses [scripted windows](tiled.json) on the song clock and reads the [look defaults](../docs/look-format.md), not your scene overrides.
Each save starts the clip from scratch.
Check live edits, real window movement, speaker delay and compositor colors in Otorama.
