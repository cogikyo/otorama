# Look format

This page lists every setting, shader input, rule and limit for a look.
If you haven't made one yet, start with [Make your own look](looks.md).

A look is the folder `looks/<id>/` beside the scene file.
It holds `look.toml`, GLSL 4.30 core source and optional data files.

- [Settings](#settings-in-looktoml), [textures](#textures), [buffers](#buffers) and [passes](#passes)
- [Shader inputs](#shader-inputs): time, sound, windows and colors
- [Output, glow and rest](#output-and-finish)
- [Errors and live edits](#files-errors-and-live-edits) and [limits](#limits)
- [Exact engine behavior](#exact-engine-behavior), for matching numbers or working on Otorama itself

## The smallest look

`looks/line/look.toml`:

```toml
settle_s = 0.7
```

`looks/line/main.frag`:

```glsl
#version 430
#include "lab.glsl"
in vec2 uv; out vec4 color;
void main() {
    float h = texture(uGlide, vec2(uv.x, .5)).r;
    float light = h * exp(-180. * abs(uv.y - .15 - .5*h));
    color = vec4(vec3(.3, .8, 3.) * light, 0.);
}
```

## Settings in `look.toml`

The file is TOML 1.0. Unknown keys, conflicting keys and wrong types are errors.
Only `settle_s` is required.

| Key        | Value               | Default                | Meaning                                  |
| ---------- | ------------------- | ---------------------- | ---------------------------------------- |
| `settle_s` | 0–10                | required               | Seconds to keep drawing after sound ends |
| `still`    | `"clear"`, `"keep"` | `"clear"`              | Clear or hold the last frame at rest     |
| `hz`       | 60 or 120           | 60                     | Fixed rate of the `step` list            |
| `scale`    | above 0, up to 1    | 1                      | Stage size as a share of the output      |
| `finish`   | `"light"`, `"srgb"` | `"light"`              | How the stage becomes the final picture  |
| `glow`     | 0–4                 | 0.4                    | Bloom gain, for `finish = "light"` only  |
| `params`   | table               | empty                  | Your own settings                        |
| `buffers`  | table               | empty                  | Storage that lasts between frames        |
| `textures` | table               | empty                  | Images you load or draw into             |
| `init`     | array of passes     | `[]`                   | Runs once on reset                       |
| `step`     | array of passes     | `[]`                   | Runs at `hz`                             |
| `draw`     | array of passes     | `[{frag="main.frag"}]` | Runs once per frame                      |

- **Numbers** may be integers or floats, and must be finite as f32.
  - Byte counts, dimensions, `groups`, `vertices` and `instances` must be positive integers.
- **Names** in `params`, `buffers` and `textures` share one namespace.
  - Each must be a GLSL identifier that isn't an engine name or `stage`.
- **`scale`** multiplies the output's pixel dimensions.
- **`finish = "srgb"`** bypasses grading and bloom. Leave out `glow` with it.
- **`draw`** must contain at least one pass that paints `stage`.

### Params

Each entry in `params` declares a uniform and its default.

| TOML value  | GLSL type | In the shader     |
| ----------- | --------- | ----------------- |
| number      | `float`   | The number        |
| `"#RRGGBB"` | `vec3`    | sRGB, each 0 to 1 |

The scene can override a value, and a live change overrides the scene. Both must match the original type.

### Textures

A string is the path to an 8-bit RGB or RGBA `.png`.
It loads as read-only RGBA8 with no color conversion, bottom row first, and is opaque if the file has no alpha.

A table makes a texture you can draw into:

| Key        | Value             | Default     | Meaning                               |
| ---------- | ----------------- | ----------- | ------------------------------------- |
| `format`   | see below         | `"rgba16f"` | Channels and precision                |
| `size`     | `[width, height]` | none        | Fixed size in pixels                  |
| `scale`    | above 0, up to 1  | 1           | Size relative to the stage            |
| `min_size` | `[width, height]` | none        | Smallest size, only with `scale`      |
| `repeat_y` | boolean           | `false`     | Repeat vertically instead of clamping |

- **Formats** are `"rgba16f"`, `"rgba8"`, `"rg32f"`, `"rgba32f"` and `"depth"` (D24).
- **Choose** either `size` or `scale`.
  - Scaled dimensions round down, with a minimum of one pixel.
  - `min_size` raises each dimension to that minimum, but never past the stage size.
- **Sampling** is linear and clamps to the edge, with no mipmaps.
  - PNGs instead repeat on both axes and use trilinear mipmaps.

Declare a texture as `uniform sampler2D name;`.
Use `sampler2DShadow` for depth, which compares with LEQUAL.

### Buffers

A whole number is a size in bytes, filled with zeros at first.
A string is the path to a `.bin` file that supplies the initial bytes.
Both must be whole 4-byte words, little-endian.

Declare a buffer as `layout(std430) buffer Block { ... };`, using its name from `look.toml`.
Storage persists separately for each output.

The fixed fields must fit in the declared size, counted through their last byte without the driver's tail padding.
An array of unspecified length may come last and may be empty. The look must keep its own indexes in bounds.

## Passes

Passes in a list run in order. Each names exactly one `comp` or `frag` shader file.
Any pass may set `kind`, an integer from 0 to 2147483647 (default 0), which the shader reads as `int uKind`.

### Compute passes

| Key      | Value            | Default  | Meaning                   |
| -------- | ---------------- | -------- | ------------------------- |
| `comp`   | path             | required | Compute shader            |
| `groups` | positive integer | 1        | Dispatches `(groups,1,1)` |

Declare the X local size in GLSL. Y and Z must both be 1.

Only compute passes may write buffers or use images.
Declare an image as `layout(rg32f) writeonly uniform image2D name;`, or with `rgba32f`.
It must match a writable texture of that format.

### Draw passes

These keys are for passes with `frag`. Without `vert`, the pass covers the whole target.

| Key         | Value                                | Default       | Needs `vert` |
| ----------- | ------------------------------------ | ------------- | ------------ |
| `frag`      | path                                 | required      |              |
| `vert`      | path                                 | none          |              |
| `vertices`  | positive integer                     | required      | yes          |
| `instances` | positive integer                     | 1             | yes          |
| `indirect`  | 0–31                                 | direct draw   | yes          |
| `mode`      | `"triangles"`, `"strip"`, `"points"` | `"triangles"` | yes          |
| `target`    | texture names                        | `["stage"]`   |              |
| `blend`     | see below                            | `"replace"`   |              |
| `clear`     | boolean                              | `false`       |              |
| `swap`      | pairs of texture names               | `[]`          |              |

**Fullscreen passes** use `frag` alone.
The fragment shader gets `in vec2 uv`, from (0,0) at the bottom left to (1,1) at the top right.

**Custom vertex shaders** use `gl_VertexID` and `gl_InstanceID`, both from zero.
There are no attributes or indices.
`"strip"` draws triangle strips, and `"points"` takes its size from the shader.
Culling, multisampling and framebuffer sRGB are off. The viewport is the whole target.

**`target`** lists up to two color textures in fragment location order, then an optional depth texture.
There must be at least one, and all must be distinct, writable and the same size.
Only a `draw` pass may target `stage`, which must then be the only color.
Attaching a depth texture turns on the LESS test and depth writes. Otherwise both are off.

**`blend`** applies to color and alpha:

| Value       | Result                   |
| ----------- | ------------------------ |
| `"replace"` | `src`                    |
| `"over"`    | `src + dst*(1-src.a)`    |
| `"add"`     | `src + dst`              |
| `"max"`     | Larger of each component |

**`clear`** resets the attached textures before the pass, colors to zero and depth to 1.
It runs even with zero instances and never clears `stage`.

**`swap`** exchanges pairs of textures after the pass, for feedback:

```toml
swap = [["wet", "nextWet"], ["dry", "nextDry"]]
```

Pairs can't share a name, and both textures in a pair must be writable with identical settings.

### Reading what a pass wrote

Never sample a texture in the pass that writes it, whether as a target or an image.
Every write is visible to the next pass, including across ticks and frames.

### Choose the instance count on the GPU

Every compute shader's header declares this persistent buffer:

```glsl
layout(std430) buffer DrawCounts { uint uInstances[32]; };
```

Write a count to `uInstances[i]` and set `indirect = i` on a later draw pass.
The pass draws `min(uInstances[i], instances)` instances, so `instances` is the upper limit.

## Shader inputs

Start each shader with `#version 430` or `#version 430 core`, then include one built-in header:

- **`lab.glsl`** declares the inputs below and your params.
- **`light.glsl`** adds color functions.
  - `lin` and `enc` convert sRGB to linear light and back.
  - `oklab` and `unlab` convert linear light to OKLab and back.
  - `blend(a, b, t)` mixes two linear colors in OKLab.

Neither header chooses a finish. Set that in `look.toml`.

### Time and size

| Input          | Value                                                       |
| -------------- | ----------------------------------------------------------- |
| `float uTime`  | Seconds of speaker time since the look started              |
| `float uDt`    | `1/hz` in `step`, seconds since the last frame in `draw`    |
| `int uStep`    | Steps completed before this one, from zero                  |
| `vec2 uSize`   | Stage width and height in pixels                            |
| `int uKind`    | The pass's `kind`                                           |
| `float uLead`  | How far ahead Otorama is set up to hear, 0 to 0.750 seconds |
| `float uAhead` | How far ahead it has actually heard, 0 to `uLead`           |

- In `draw`, `uStep` is the number of the latest step. It's zero in `init` and in looks without a `step` list.
- `uDt` in `draw` is one screen refresh at start and after waking from rest. It's zero in `init`.
- All passes in one run of a list see the same inputs.

### Sound

Textures are `sampler2D` with linear filtering, clamped to the edge, at f32 per channel.
Red is left and green is right. Low frequencies are at the left of the texture.

| Input           | Size         | Range      | Best for                                         |
| --------------- | ------------ | ---------- | ------------------------------------------------ |
| `uGlide`        | 48×1 RG      | 0 to 1     | Motion, already smoothed at speaker time         |
| `uBands`        | 48×1 RG      | 0 to 32    | The newest raw amplitudes, ahead of the speakers |
| `uHistory`      | 192×256 RGBA | see below  | Fine detail and the last five seconds            |
| `uWave`         | 4096×1 RG    | −16 to 16  | The waveform, newest at the right                |
| `uDetail`       | 96×1 RG      | −150 to 64 | Speaker-time dB, 30 Hz to 8 kHz, `draw` only     |
| `float uHit`    |              | 0 to 1     | Sudden sounds, fading over 120 ms, `draw` only   |
| `float uBuild`  |              | −1 to 1    | Above 0 as the music swells, below as it falls   |
| `float uNowRow` |              | 0 to 255   | The `uHistory` row playing on the speakers now   |

**Read history at speaker time** at Y = `(uNowRow + .5) / 256.`:

```glsl
vec4 now = texture(uHistory, vec2(pitch, (uNowRow + .5) / 256.));
```

Each row is 20 ms, and higher rows are older. Row zero is the newest.
Red and green are raw amplitude from 0 to 32.
Blue and alpha are smoothed left and right, with −72 to 0 dB mapped to 0–1.

**`uGlide`** maps −60 to −14 dB onto 0–1.
Its smoothing depends on `uLead`: from 0.140 up it's centered on speaker time, and below that it's a fast spring.
If your look needs to know which, test `uLead` and never `uAhead`.

**`uDetail` and `uHit`** are for motion in full detail.
[`bars`](../examples/looks/bars/) runs its own springs on `uDetail` in a `draw` compute pass, once per frame.

### Windows

| Input                  | Value                                              |
| ---------------------- | -------------------------------------------------- |
| `int uCount`           | Number of windows, 0 to 16                         |
| `vec4 uWindows[16]`    | Left, bottom, width and height, each 0 to 1        |
| `vec3 uWindowInfo[16]` | ID (1–16777215), opacity (0–1), and focus (0 or 1) |

- The list covers active regular and special workspaces plus pinned windows, clipped to this output.
  - Windows with no area or full transparency are left out.
- If there are more than 16, the focused window stays, then the largest. Ties go by ID.
- Entries are sorted by an ID that stays with its window. Unused entries are zero.
- Positions and opacity are estimates, so never use them as an exact mask.
  - Unknown opacity counts as 1.
- If window data is missing, malformed or over 250 ms old, `uCount` is zero.

### Album colors

`vec3 uAlbum[5]` holds five sRGB colors from 0 to 1, taken from `album0` to `album4` in the scene's palette.
If any is missing, all five fall back to `#11152d`, `#455ab6`, `#9a8bee`, `#f29372` and `#ffe0bb`.

## Output and finish

`stage` is RGBA16F and is cleared once before each `draw` list.

- **RGB** is light to add, in linear units and already multiplied by coverage.
  - It may go above 1 and above alpha.
- **Alpha** is the fraction of wallpaper to block.

| `finish`  | What happens to the stage                                              |
| --------- | ---------------------------------------------------------------------- |
| `"light"` | Adds bloom, rolls off highlights, converts to sRGB, dithers by ±1 code |
| `"srgb"`  | Uses color and shade as they are, already encoded                      |

With `glow = 0`, the light finish skips bloom and keeps the rest.
Both finishes scale a smaller stage up to the output bilinearly.
The desktop result is `color + (1-shade)*wall` in sRGB. It relies on Hyprland SDR, with no HDR fallback.

## Rest

Otorama paints while either channel has new samples above 7e−5, then for `settle_s` more seconds.
After that it keeps the last frame or clears once, and stops all steps, frames and window checks.
A look that starts in silence draws one frame and rests.

Sound wakes it with fresh windows, aged audio and one new step.
The look keeps its stored state, and the time spent resting is not replayed.

An edit made at rest may repaint once. If it keeps the look's state, that repaint skips `step`.

## Files, errors and live edits

Use regular files inside the look folder. Links, absolute paths and `..` are errors.

Put `#include "path"` on its own line, with a path from the look's root, to share code between shaders.
Includes are expanded before the preprocessor runs, and cycles are errors.
Use exactly one built-in header per shader, and don't write `#extension` or `#line`. Comments are ignored for these checks.

Errors give `relative-file:line`, counted from 1, with the list, pass index, shader stage and driver log.
If a failure has no location of its own, the error names the line in `look.toml` that led to it.

Otorama watches the manifest, shaders, includes and data files, including files that are replaced.
It swaps in the latest valid edit between frames.
On an error it keeps the previous version, or fails if there isn't one.

**These edits keep the look's state:**

- parameter values of the same type
- `glow`, `settle_s` and `still`
- shaders used only by raster passes in `draw`, if storage layouts don't change

**Everything else resets it.**
A reset restores the initial buffer bytes and texture names, zeros counts and writable colors, clears depth to 1 and restarts time.
Resizing, changing the look or audio route, losing the route, or a clock running backwards also resets it.
Previews in the studio always restart from the beginning of the clip.

## Limits

| What                                        | Limit                   |
| ------------------------------------------- | ----------------------- |
| Files                                       | 64, and 64 MiB in total |
| `look.toml`                                 | 64 KiB                  |
| Include depth                               | 8 levels                |
| One shader after includes                   | 1 MiB                   |
| Params                                      | 64                      |
| Buffers                                     | 7, at 32 MiB each       |
| Textures                                    | 16                      |
| Passes in all three lists                   | 32                      |
| Any texture or output dimension             | 8192 pixels             |
| Memory per output                           | 512 MiB                 |
| Compute groups per pass                     | 8192                    |
| Threads per group                           | 256                     |
| Compute invocations plus vertices per frame | 8,388,608               |

- **Memory** includes decoded images, depth, mipmaps, the stage and the finish.
- **The per-frame count** adds `init`, four runs of `step` and `draw`, each at its declared maximum.
- Incomplete targets, undeclared inputs, mismatched layouts and anything past the device's own limits are also errors.

These limits can't stop a slow shader loop or a GPU hang.
If the GPU context is lost, Otorama turns off the look that caused it and rebuilds once.

## Exact engine behavior

You don't need this section to write a look.
It fixes the numbers so the studio and Otorama agree.
“Studio” files here live in the studio folder, which isn't in this repository yet.
Paths starting `3d0fd59:` are files in that commit.

### Clocks

At capture time `t` each output has speaker time `S = t - L` in seconds.
Times round down to a sample at 48 kHz stereo.
Sample zero starts the hop grid, even when a preview starts mid-song.

- **`uLead`** is `L = max(0, configured delay − one refresh)`, from 0 to .750.
  - An unlisted sink has zero delay, and an unknown refresh rate counts as 60 Hz.
  - The studio's `--ahead` supplies L directly in milliseconds.
- **`uTime`** is S minus the first S.
- **`uDt`** in `draw` is elapsed speaker seconds.
- **`uStep`** counts executed ticks from zero.

`init` runs once on reset.
`step` then runs at the first paint and every `1/hz` through the current S, and `draw` runs once per ready frame.
Empty step lists are skipped.
If more than four ticks are due, the backlog is discarded and one tick starts at the current S.

### Delivered audio

Every snapshot, even during catch-up, caps delivered audio at `D = min(t, newest sample stamp)`.
`init` uses the first draw's inputs with `uDt = 0`.

- Analysis runs through `A = D`.
- When `t-D > .051`, A advances to t with zeros.
  - Missing hops and history rows are forced to zero, including BA.
- Data beyond A is never exposed.
- **`uAhead`** is `max(0, D-S)`.
- Before any samples, `A = S`, `uAhead = 0` and the sound is silent. Only a missing route also zeros L.
- Nonfinite samples, magnitudes below 1e−6, gaps and prehistory become zero.
- PCM is clamped to ±16, where 1 is full scale.

### Sound inputs

H is the latest 5 ms hop at or before A. R is the latest 20 ms boundary at or before A.

**`uWave`** ends at A inclusive.

**`uBuild`** is `(r400-r3000)/(r400+r3000+.01)`, using trailing stereo RMS over 400 and 3000 ms through H.

**`uHistory`** stores every fourth hop, starting at sample zero inclusive.
Row zero is at R and row i is at `R − i*.020` seconds.
`uNowRow = clamp((R-S)/.020, 0, 255)` and is fractional.
It uses the bank in the studio's `audio.py`:

- Band edges are `30*600^(i/192)` Hz.
- The window is a trailing Hann, N=4096 where the band's geometric center is below 400 Hz and 1024 otherwise.
- The FFT is zero-padded to 2N and normalized by `2/sum(Hann)`.
- RG is raw amplitude, the larger of the in-band bins and the interpolated center.
- BA maps −72…0 dB to 0–1 with clamping.
  - Each hop closes `1-exp(-5/tau_ms)` of the gap, with tau 18 for attack and 160 for release.

**`uBands`** takes the raw maximum per channel over consecutive groups of four at H.
It can be up to three hops newer than row zero.

**`uGlide`** starts each hop from those maxima, with −60…−14 dB mapped to 0–1 and clamped.

- For `uLead` ≥ .140 it's the studio's centered Gaussian.
  - The center is `c = max(0, (H-S-(N-1)/96000)/.005)`, choosing N by the 48-band centers.
  - Hop age j ≥ 0 has weight `exp(-.5*((j-c)/9)^2)*clamp(2*c+1-j,0,1)`, then weights are normalized.
- Otherwise it's the unrounded height of `Bar.advance` from `3d0fd59:src/motion.blood`.
  - `step` and paint have independent cursors.
  - The spring steps are `uDt/.016` up and `uDt/.046` down, with no tilt or neighbor mix.

**`uDetail` and `uHit`** are separate from the studio grid and follow `3d0fd59:src/{spectrum,motion}.blood`.

- Hops are 256 samples, stamped at their exclusive end.
- Five octave FFTs give 96 log bands from 30 Hz to 8 kHz.
- Values are pre-gain dBFS clamped to −150…64, with −150 for missing data.
- `uHit` is the hit from `Motion.step`, decaying to zero in 120 ms.
- For bars and ring, run the distinct mixes and springs from `examples/costello.toml` in a draw compute pass.
  - Run it once per paint, not per fixed tick.

**Late batches.** Short `uGlide` and `uDetail` take the maximum of new hops through S.
They ignore hops older than a tick or refresh, plus one block, plus 8 ms.
A block is at most 2048 samples, and one hop in the studio.
With no fresh hop they hold the last one for a block plus 8 ms, then go silent.

### Windows

Windows use estimates at t.
In the studio, scripted keys hold at S and never expire.
Album colors come from the palette in Otorama and from the studio's album order there.

### Indirect draws

A compute dispatch by the host writes the private `DrawArraysIndirect` words for each pass: `(vertices, min(uInstances[i],instances), 0, 0)`.
One dispatch and command barrier can serve all indirect draws until the look's next compute pass, which may change `uInstances`.
The command buffer is never bound to a look, and compute dispatch is never indirect.
After each compute pass the host issues `GL_ALL_BARRIER_BITS`.

### Finish

The host uses the studio's `Finish` in `studio.py` and its shaders in `finish/`.
Bloom has six R11G11B10F levels, starting at half the stage size.
The dither is stationary.

`grade.frag` samples the stage bilinearly at output UVs and omits the wall term.
`"srgb"` samples the encoded light and shade directly, with the same upscale.
Color and shade are clamped separately to RGBA8.

### Rest

Painting continues for `settle_s` after the last speaker timestamp above the threshold.
The host never reads GPU state back to decide whether a look is alive.
At rest it stops ticks, paints, callbacks, commits and window polling.

### Loading

Shaders link off-thread, and the latest edit is validated before the swap at a frame boundary.
Numeric `#line` IDs are mapped on entry to and return from each include.
Sizes are checked before allocation.
Robust GL access is required.

## Corona, a full example

[Corona's manifest](../examples/looks/corona/look.toml) uses most of the format in one place.

- `step.comp` shares `State` through `state.glsl`, and writes eight ages of the sound to `bands`.
  - It sets `uInstances` for the strands, echoes, flares and seams.
  - It clamps delayed history indexes at both ends.
- `notes.comp` runs at paint time and smooths `uDetail` into two rows of `notes` for tiled edges.
- `fiber.vert` recovers local strand IDs from the cumulative ends of the seams.
- `wall_luma` is a Corona param, not an engine input.
  - Set it by hand to the mean linear luminance of the visible wallpaper: 0.2126 R + 0.7152 G + 0.0722 B.
