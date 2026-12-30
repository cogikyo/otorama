# Look format

This page lists every setting, shader input, rule and limit for a look.
If you haven't made one yet, start with [Make your own look](looks.md).

A look is a folder with `look.toml`, GLSL 4.30 core source and optional data files.
Otorama looks for `looks/NAME/` beside the [scene file](../README.md#save-a-scene) first, then in the bundled [looks](../examples/looks/).
`./otorama ctl looks` lists the names. `./otorama ctl look NAME` switches all selected screens without saving the change.

- [Settings](#settings-in-looktoml), [textures](#textures), [buffers](#buffers) and [passes](#passes)
- [Shader inputs](#shader-inputs): time, sound, windows, pointer and colors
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

| Key        | Value                      | Default                | Meaning                                  |
| ---------- | -------------------------- | ---------------------- | ---------------------------------------- |
| `settle_s` | 0–10                       | required               | Seconds to keep drawing after sound ends |
| `still`    | `"clear"`, `"keep"`, 10–60 | `"clear"`              | Clear, hold or keep drawing at this fps  |
| `hz`       | 60 or 120                  | 60                     | Fixed rate of the `step` list            |
| `scale`    | above 0, up to 1           | 1                      | Stage size as a share of the output      |
| `finish`   | `"light"`, `"srgb"`        | `"light"`              | How the stage becomes the final picture  |
| `glow`     | 0–4                        | 0.4                    | Bloom gain, for `finish = "light"` only  |
| `params`   | table                      | empty                  | Your own settings                        |
| `buffers`  | table                      | empty                  | Storage that lasts between frames        |
| `textures` | table                      | empty                  | Images you load or draw into             |
| `init`     | array of passes            | `[]`                   | Runs once on reset                       |
| `step`     | array of passes            | `[]`                   | Runs at `hz`                             |
| `draw`     | array of passes            | `[{frag="main.frag"}]` | Runs once per frame                      |

- **Numbers** may be integers or floats, and must be finite as f32.
  - Byte counts, dimensions, `groups`, `vertices` and `instances` must be positive integers.
- **Names** in `params`, `buffers` and `textures` share one namespace.
  - Use GLSL identifiers without a `gl_` prefix or a double underscore.
  - `stage`, `DrawCounts`, the [shader inputs and helpers](#shader-inputs) and both `OTORAMA_` defines are reserved.
- **`scale`** multiplies the output's pixel dimensions.
- **`finish = "srgb"`** bypasses grading and bloom. Leave out `glow` with it.
- **`draw`** must contain at least one pass that paints `stage`.

### Params

Each entry in `params` declares a uniform and its default.

| TOML value  | GLSL type | In the shader     |
| ----------- | --------- | ----------------- |
| number      | `float`   | The number        |
| `"#RRGGBB"` | `vec3`    | sRGB, each 0 to 1 |

In the scene, `params.bars.left_color = "#ff7f50"` changes the color on every screen that uses Bars.
You can also give a color name from the scene's `colors` table or palette file.
`./otorama ctl set bars left_color '#ff7f50'` overrides that setting until the next successful reload or `ctl look`.
[Automatic switches](../README.md#choose-looks-by-song) keep the override.
Scene and live values must match the original type. The studio uses the look's defaults.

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

For a fixed layout, let Otorama count the bytes:

```toml
buffers.State = "auto"
```

Use the same block name and `std430` layout in every shader that uses it:

```glsl
layout(std430) buffer State { vec2 room; vec2 line[48]; };
```

`"auto"` counts through the last byte of the active fields across passes, without the driver's tail padding.
Here that's 392 bytes.
An unsized array or a block with no active fields is an error with `"auto"`.

You can also give a **byte count** or the path to a **`.bin` file**.
The size must be a positive multiple of four bytes.
Storage starts at zero unless a file supplies the initial bytes in little-endian order.
It persists separately for each output.

With either explicit size, an unsized array may come last.
The fixed fields and the padding up to the start of the array must fit, but the array itself can be empty.
Keep indexes within its length.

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
Keep NaN and infinity out of a texture that feeds itself, since a nonfinite pixel survives blending until the texture is cleared.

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

- **[`lab.glsl`](../examples/lab.glsl)** declares the inputs below, your params and `heard(pitch, age)`.
- **[`light.glsl`](../examples/light.glsl)** includes everything in `lab.glsl` and adds these functions:
  - `lin` and `enc` convert sRGB to linear light and back.
  - `oklab` and `unlab` convert linear light to OKLab and back.
  - `blend(a, b, t)` mixes two linear colors in OKLab.
  - `gradient(a, b, t)` takes two sRGB colors and returns `blend(lin(a), lin(b), t)` in linear light.
  - `curve(bands, pitch)` smooths a `vec2 bands[48]` array with a cubic B-spline.
    It returns both channels and clamps pitch to 0–1, repeating the end bands.

Neither header chooses a finish. Set that in `look.toml`.

In shared code after the include, use `#ifdef OTORAMA_DRAW` for passes in the `draw` list and `#ifdef OTORAMA_COMPUTE` for compute shaders in any list.
A compute pass in `draw` gets both defines, so it can read `uDetail` and `uHit` and write `uInstances`.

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
- At start and after waking from rest, `uDt` in `draw` is one [picture interval](#clocks). It's zero in `init`.
- All passes in one run of a list share a snapshot of time, sound and windows.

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
| `float uDrop`   |              | 0 to 1     | Eight-second lead-in to a remembered drop        |
| `float uNowRow` |              | 0 to 255   | The `uHistory` row playing on the speakers now   |

**`heard(float pitch, float age)`** returns a `vec4` from `uHistory`.
Pitch runs from 0 (bass) to 1 (treble). Age is seconds before speaker time:

```glsl
vec2 now = heard(uv.y, 0.).ba;
vec2 echo = heard(uv.y, .25).ba;
```

Row zero is the newest. Each row after it is 20 ms older.
`heard` samples at Y = `(uNowRow + 50. * age + .5) / 256.` with linear filtering and edge clamping.
Red and green are raw amplitude from 0 to 32.
Blue and alpha are smoothed left and right, with −72 to 0 dB mapped to 0–1.

**`uGlide`** maps −60 to −14 dB onto 0–1.
Its smoothing depends on `uLead`: from 0.140 up it's centered on speaker time, and below that it's a fast spring.
If your look needs to know which, test `uLead` and never `uAhead`.

**`uDetail` and `uHit`** are for motion in full detail.
[`bars`](../examples/looks/bars/) runs its own springs on `uDetail` in a `draw` compute pass, once per frame.

**`uDrop`** rises linearly from 0 to 1 over the eight seconds before a remembered drop, then resets to 0 at the drop.
Every pass gets the value at speaker time.
It stays at 0 if [song memory](../README.md#remember-drops) is off, the song is unknown or the sound doesn't match.
A match that arrives during the ramp skips that drop.
This input never wakes a resting look.
Try `--drop 12` in the [studio](../studio/README.md) to preview a ramp from seconds 4 to 12.

### Windows

| Input                  | Value                                           |
| ---------------------- | ----------------------------------------------- |
| `int uCount`           | Number of windows, 0 to 16                      |
| `vec4 uWindows[16]`    | Left, bottom, width and height, each 0 to 1     |
| `vec3 uWindowInfo[16]` | ID (1–16777215), coverage (0–1), focus (0 or 1) |

- The list covers visible windows on active regular and special workspaces, plus pinned windows.
  - Otorama clips them to this output and skips hidden, unmapped and zero-area windows.
- If there are more than 16, the focused window stays, then the largest. Ties go by ID.
- Entries are sorted by an ID that stays with its window. Unused entries are zero.
- If window data is missing, malformed or over 250 ms old, `uCount` is zero.

**`uWindowInfo[i].y` estimates how much of the rectangle you can treat as covered.**
Hyprland reports where a window is going, so the rectangle can get there before the window.
New, moved, resized and newly visible windows start at 0.05.
After 300 ms the estimate rises to 1 by 380 ms.
Floating windows can move without warning, so their estimate stops at 0.4.

Use this value to soften an effect near windows. It isn't compositor alpha or an exact mask.
The studio knows the animation in advance and reports the scripted opacity instead, skipping fully transparent windows.

### Pointer

| Input               | Value                                          |
| ------------------- | ---------------------------------------------- |
| `vec4 uPointer`     | Cursor `(x, y)` UV and `(dx, dy)` displacement |
| `vec3 uPointerInfo` | `(over, down, press)`, each 0 or 1             |

Background pointer input is opt-in.
Only background looks that reference `uPointer` or `uPointerInfo` accept pointer events; other looks stay click-through.
Both inputs are available in `init`, `step` and `draw`, and are always zero in `init`, when `over` is zero, and in the studio.

- **Coordinates** match `uv` and `uWindows`: `(0, 0)` at the bottom left and `(1, 1)` at the top right of this output's uncovered background.
- **Displacement `(dx, dy)`** is the UV travel since the previous `step` or `draw`, with independent cursors for `step` and `draw`.
  - Entering the surface anchors the previous position to the entry point, so an enter without later motion gives zero delta.
  - Multi-tick `step` batches split travel linearly across ticks.
- **State `(over, down, press)`** tracks focus and the primary button (`BTN_LEFT`).
  - `over` is 1 while the cursor rests on this output's uncovered background.
  - `down` is 1 while the primary button is held on the surface, or latched for one snapshot after a press and release between snapshots.
  - `press` is 1 for one `draw` snapshot and the first tick of a `step` batch after a primary-button press.

### Album colors

`vec3 uAlbum[5]` holds five sRGB colors with components from 0 to 1.
Otorama and the studio sort them by OKLab lightness, from `uAlbum[0]` (darkest) to `uAlbum[4]` (lightest), including colors from `--cover`.

Set `album0` through `album4` in the scene's colors or palette file in any order.
If any is missing, all five fall back to `#11152d`, `#455ab6`, `#55b4b0`, `#f29372` and `#ffe0bb`.

With [song palettes](../README.md#choose-colors-by-song), the desktop changes only `uAlbum`, leaving named colors in `params` alone.
The host pairs swatches by lightness rank and mixes them in OKLab with smoothstep over four seconds.
Read `uAlbum` directly in `step` or `draw` to follow the glide.
All screens share the same transition, which continues through rest without requesting frames.

## Output and finish

`stage` is RGBA16F and is cleared once before each `draw` list.

- **RGB** is light to add, already multiplied by coverage.
  - Use linear light for `"light"` and encoded sRGB for `"srgb"`.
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

Otorama paints at full rate while either channel has new samples above 7e−5, then for `settle_s` more seconds.
After that, `"keep"` holds the last frame, `"clear"` clears once, and both stop all steps, frames and window checks.
In silence, `"keep"` starts with one frame and holds it, including the window positions, and `"clear"` starts transparent.

An integer `still` from 10 to 60 keeps the look stepping and drawing in silence at up to that many frames per second, including before any sound has played.
A look that runs for days should add up `uDt` in a buffer and wrap it, because `uTime` loses precision.
The lowest applicable cap among `still`, `max_fps` and `[calm]` wins.
Time and look state run on without a jump when sound starts or stops.
At rest, Otorama polls windows only if the look reads windows or the scene enables `[calm]`, and pauses when the screen sleeps.

Sound wakes a `"clear"` or `"keep"` look with fresh windows, aged audio and one new step, keeping its stored state without replaying the time spent resting.
On a background look that reads `uPointer` or `uPointerInfo`, pointer activity also wakes the look and holds full rate while the primary button is held and for `settle_s` after the last pointer event.
An edit made at rest on `"clear"` or `"keep"` may repaint once; if it keeps the look's state, that repaint skips `step`.

## Files, errors and live edits

Use regular files inside the look folder. Links, absolute paths and empty, `.` or `..` path components are errors.

Put `#include "path"` on its own line, with a path from the look's root, to share code between shaders.
Includes are expanded before the preprocessor runs, and cycles are errors.
Use exactly one built-in header per shader, and don't write `#extension` or `#line`. Comments are ignored for these checks.

Shader errors give a file and line, counted from 1, with the list, pass index and shader stage.
For compiler errors, Otorama shows the driver log unless it can explain the problem directly.
For errors without a shader location, check the entry in `look.toml`.

Otorama watches the manifest, shaders, includes and data files, including files that are replaced.
It swaps in the latest valid edit between frames.
On an error it keeps the previous version, or fails if there isn't one.

**These edits keep the look's state:**

- parameter values of the same type
- album colors and song palettes
- `glow`, `settle_s` and `still`
- adding, changing or removing `max_fps` or `[calm]` in the scene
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
| One shader file or expanded shader          | 1 MiB                   |
| Params                                      | 64                      |
| Buffers                                     | 7, at 32 MiB each       |
| Textures                                    | 16                      |
| Passes in all three lists                   | 32                      |
| Any texture or output dimension             | 8192 pixels             |
| Memory per output                           | 512 MiB                 |
| Compute groups per pass                     | 8192                    |
| Threads per group                           | 256                     |
| Compute invocations plus vertices per batch | 8,388,608               |

- **Memory** includes buffers, decoded images, depth, mipmaps, sound textures, the stage and bloom.
  - A crossfade also needs four bytes per output pixel for the old picture.
- **The batch limit** counts `init`, four runs of `step` and `draw`, each at its declared maximum.
- Incomplete targets, undeclared inputs, mismatched layouts and anything past the device's own limits are also errors.

These limits can't stop a slow shader loop or a GPU hang.
If the GPU context is lost, Otorama turns off the look that caused it and rebuilds once.

## Exact engine behavior

You don't need this section to write a look.
It fixes the numbers so the studio and Otorama agree.
Studio files named here are in [`studio/`](../studio/).

### Clocks

At capture time `t` each output has speaker time `S = t - L` in seconds.
Times round down to a sample at 48 kHz stereo.
Sample zero starts the hop grid, even when a preview starts mid-song.

- **`uLead`** is `L = max(0, configured delay − one physical refresh)`, from 0 to .750.
  - An unlisted sink has zero delay, and an unknown refresh rate counts as 60 Hz.
  - The studio's `--ahead` supplies L directly in milliseconds.
- **`uTime`** is S minus the first S.
- **`uDt`** in `draw` is elapsed speaker seconds.
- **`uStep`** counts executed ticks from zero.

On the desktop the picture interval is `n` physical refreshes, one by default.
With a [scene limit](../README.md#limit-the-frame-rate), `n` is the smallest positive integer for which `refresh_hz / n ≤ 1.01 × max_fps`.
For example, 60 fps on a 144 Hz screen gives `n = 3` and 48 fps.
With [calm](../README.md#dim-the-picture-behind-windows), the lower limit applies on screens with at least one visible window.
The new interval starts at the next picture, after any intervening steps.
The studio uses its own frame rate.

Otorama waits for the previous Wayland frame callback before drawing again.
The first picture, edits and the clear at rest can precede the picture deadline.
During playback, Otorama clamps the previous deadline to the range from half a physical refresh ago to now, then adds one picture interval.
This lets a late frame catch up a little and prevents early edits from pushing later pictures further into the future.
On the first picture or wake, the interval starts now.

`init` runs once on reset.
`step` then runs at the first paint and every `1/hz` through the current S, and `draw` runs once per ready frame.
Empty step lists are skipped.
When `n > 1` and the look is drawing continuously, Otorama also wakes for the third pending tick if it falls before the next picture and the callback has arrived.
It runs the due ticks without painting or requesting another callback.
In either kind of batch, if more than four ticks are due, Otorama discards the backlog and starts one tick at the current S.

### Delivered audio

Every snapshot, even during catch-up, caps delivered audio at `D = min(t, newest sample stamp)`.
`init` uses the first draw's time with `uDt = 0`.
At short lead the `uGlide` springs haven't moved yet, so `init` sees zeros.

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
- Otherwise it's the unrounded spring height from [`motion.blood`](../src/motion.blood).
  - `step` and paint have independent cursors.
  - The spring steps are `uDt/.016` up and `uDt/.046` down, with no tilt or neighbor mix.

**`uDetail` and `uHit`** use a separate grid in [`spectrum.blood`](../src/spectrum.blood) and [`motion.blood`](../src/motion.blood).

- Hops are 256 samples, stamped at their exclusive end.
- Five octave FFTs give 96 log bands from 30 Hz to 8 kHz.
- Values are pre-gain dBFS clamped to −150…64, with −150 for missing data.
- `uHit` falls by 1 per 120 ms, down to zero.
  - After the first draw it also catches the strongest new hit between frames, up to a second old.
- [Bars](../examples/looks/bars/motion.comp) runs separate mixes and springs for the two strips and the ring once per paint.

**Late batches.** Short `uGlide` and `uDetail` take the maximum of new hops through S.
They ignore hops older than a tick in `step` or a picture interval in `draw`, plus one block and 8 ms.
A block is at most 2048 samples, and one hop in the studio.
With no fresh hop they hold the last one for a block plus 8 ms, then go silent.

### Windows

The desktop estimates rectangles at t, easing toward changed bounds over 150 ms.
It takes the new bounds immediately if the last report was stale, the window was invisible or the bounds changed at most 50 ms ago.
For age in milliseconds since the last change, coverage is `clamp((age - 300) / 80, 0.05, cap)` with `cap` 0.4 for floating windows and 1 otherwise.
If Hyprland window data goes missing or stale, `[calm]` keeps the last valid decision for each screen even though `uCount` falls to zero.
Until the first valid report the picture stays at full strength and its usual rate.

The studio interpolates bounds and opacity at S with smoothstep and holds the last key without expiry.
It uses `--cover` for album colors if supplied, otherwise the timeline's `album` array or the default colors.

### Indirect draws

A compute dispatch by the host writes the private `DrawArraysIndirect` words for each pass: `(vertices, min(uInstances[i],instances), 0, 0)`.
One dispatch and command barrier can serve all indirect draws until the look's next compute pass, which may change `uInstances`.
The command buffer is never bound to a look, and compute dispatch is never indirect.
After each compute pass the host issues `GL_ALL_BARRIER_BITS`.

### Finish

The desktop [finish](../src/finish.blood) matches the studio's `Finish` in `studio.py` and its shaders in `finish/`.
Bloom has six R11G11B10F levels, starting at half the stage size.
The dither is stationary.

`grade.frag` samples the stage bilinearly at output UVs and omits the wall term.
`"srgb"` samples the encoded light and shade directly, with the same upscale.
Color and shade are clamped separately to RGBA8.
When switching looks with a picture on screen, the desktop fades from a snapshot of that picture over 280 ms with smoothstep.
The desktop takes the snapshot at full strength, then multiplies all four channels by the screen's opacity after the crossfade.
The first picture starts at the target opacity.
Later pictures move toward the target by at most 1 per second, even across look switches.
The studio ignores `[calm]`.

### Rest

Full-rate painting continues for `settle_s` after the last speaker timestamp above the threshold.
For background looks reading `uPointer` or `uPointerInfo`, full-rate painting also continues while the primary button is held and for `settle_s` after the last pointer event, measured on monotonic time independently of audio delay.
The host never reads GPU state back to decide whether a look is alive.
With `"clear"` or `"keep"`, rest stops ticks, paints, callbacks, commits and window polling.
With an integer `still`, rest caps the picture interval with the same whole-refresh spacing as `max_fps`, keeps fixed steps running, and lifts the cap on the next refresh when sound arrives.
It polls Hyprland at rest only for its own window inputs or `[calm]`, keeps its buffers across audio route or delay changes, and leaves the frame callback pending while a screen sleeps so the compositor pauses and resumes it without polling.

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
- `roots.comp` places strands along window edges and counts them in `uInstances[4]`.
- `fiber.vert` recovers local strand IDs from the cumulative ends of the seams.
- `wall_luma` is a Corona param, not an engine input.
  - Set it by hand to the mean linear luminance of the visible wallpaper: 0.2126 R + 0.7152 G + 0.0722 B.
