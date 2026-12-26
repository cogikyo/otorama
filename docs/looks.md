# Make your own look

A look is a folder of text files: `look.toml` holds the settings and GLSL shaders draw the picture.
Otorama supplies the sound, the window positions and the glow, so there's nothing to compile.

You'll start with a single line and build this, one save at a time:

![The finished look: two glowing lines reach in from the sides of an empty desktop, then squeeze into the margins beside tiled windows](looks.jpg)

Left is an empty desktop. Right is the same look making room for windows.

## Start the preview

The [studio](../studio/README.md) plays a song file through your look and writes a short video.
Check its README for what to install, then run this from the repository root:

```bash
./studio/render new my-look
./studio/render my-look song.flac --start 30 --watch --windows empty
```

Your look is now in `examples/looks/my-look/`.
Replace `song.flac` with any song FFmpeg can read, and pick a `--start` second where it gets going.
When it prints `Preview:`, open `out/my-look.mp4`.
Leave the command running. It renders three new seconds each time you save, so reopen the video to see the change.
Without the studio, copy `examples/looks/line` to `examples/looks/my-look` and [put it on your desktop](#put-it-on-your-desktop) now.
Leave out `[stage.params]` until step 3 adds `reach`.

A mistake can't break anything.
The old preview stays, and the terminal names the file and line, such as `main.frag:11(16): error: no function with name 'exxp'`.

If you know Shadertoy, these are the differences:

| Shadertoy             | Otorama                                                     |
| --------------------- | ----------------------------------------------------------- |
| `fragCoord`           | `uv`, from (0,0) at bottom left to (1,1) at top right       |
| `iResolution`         | `uSize`, in pixels                                          |
| `iTime`, `iTimeDelta` | `uTime`, `uDt`, in seconds                                  |
| `iChannel0` sound     | `uGlide`, 48 bands from 0 to 1, left in `.r`, right in `.g` |
| `fragColor` alpha     | How much wallpaper to block, with RGB as light on top       |
| Buffers A to D        | Textures and buffers you name in `look.toml`                |

## 1. Let the sound move it

You have the [`line`](../examples/looks/line/) look: a blue line across the bottom that rises with the music, bass on the left.
Turn it on its side so pitch runs up the screen and loudness pushes the line inward.

**`main.frag`**

```glsl
#version 430
#include "lab.glsl"
in vec2 uv;
out vec4 color;

void main() {
    float level = texture(uGlide, vec2(uv.y, .5)).r;
    float light = exp(-180. * abs(uv.x - .3 * level));
    color = vec4(vec3(.3, .8, 3.) * light, 0.);
}
```

**You'll see** a jagged blue line down the left side, with bass at the bottom and treble at the top.

`uGlide` is the input to reach for first. It's already smoothed and lined up with your speakers.
`exp(-180. * abs(distance))` draws a line: brightest where the distance is zero, fading to each side.

Try `.6 * level` for a wilder line, or `-40.` for a softer one.

## 2. Use both channels

Give the left channel the left edge and the right channel the right edge.

**`main.frag`**

```glsl
#version 430
#include "lab.glsl"
in vec2 uv;
out vec4 color;

void main() {
    int side = uv.x < .5 ? 0 : 1;
    float edge = min(uv.x, 1. - uv.x);

    float level = texture(uGlide, vec2(uv.y, .5))[side];
    float light = exp(-180. * abs(edge - .3 * level));
    color = vec4(vec3(.3, .8, 3.) * light, 0.);
}
```

**You'll see** two lines facing each other. They differ wherever the song puts an instrument to one side.

`edge` is the distance to the nearest side of the screen, so one formula draws both lines.

## 3. Add your own settings

Anything under `[params]` becomes a variable in every shader.
Numbers arrive as `float` and colors as `vec3`.

**`look.toml`**

```toml
settle_s = 0.7

[params]
low = "#ff9a4d"
high = "#4db8ff"
reach = 0.3
```

**`main.frag`**

```glsl
#version 430
#include "light.glsl"
in vec2 uv;
out vec4 color;

void main() {
    int side = uv.x < .5 ? 0 : 1;
    float edge = min(uv.x, 1. - uv.x);

    float level = texture(uGlide, vec2(uv.y, .5))[side];
    float light = exp(-180. * abs(edge - reach * level));
    vec3 tint = blend(lin(low), lin(high), uv.y);
    color = vec4(2. * tint * light, 0.);
}
```

**You'll see** orange bass fading through a pale middle into blue treble. Change a color in `look.toml` and save to try another pair.

The first include is now `light.glsl`, which adds color helpers to everything in `lab.glsl`.
Use `lin` on every color setting, because you write light and hex codes aren't light.
`blend` mixes two colors in OKLab, which keeps the steps between them even to the eye.

## 4. Make room for windows

A look draws behind your windows, so on a busy desktop only the margins show.
Read the window positions and keep the line inside them.

Stop the preview with Ctrl+C and start it again with practice windows that move, close and leave:

```bash
./studio/render my-look song.flac --watch --windows tiled --length 8
```

The windows follow song time, so leave out `--start` to see the whole sequence.

**`main.frag`**

```glsl
#version 430
#include "light.glsl"
in vec2 uv;
out vec4 color;

void main() {
    int side = uv.x < .5 ? 0 : 1;
    float edge = min(uv.x, 1. - uv.x);

    float room = reach;
    for (int i = 0; i < uCount; i++) {
        vec4 w = uWindows[i];
        room = min(room, side == 0 ? w.x : 1. - w.x - w.z);
    }

    float level = texture(uGlide, vec2(uv.y, .5))[side];
    float light = exp(-uSize.x / 6. * abs(edge - room * level));
    vec3 tint = blend(lin(low), lin(high), uv.y);
    color = vec4(2. * tint * light, 0.);
}
```

**You'll see** both lines squeezed into the side margins, then spreading out when the desktop empties at about six seconds.
The glow floods the narrow margins. Step 6 fixes that.

`uWindows` holds `uCount` windows as left, bottom, width and height, on the same 0 to 1 scale as `uv`.
`uSize.x / 6.` makes the line fade over six pixels at any screen size.

Watch the moment a window closes: the line jumps in a single frame.
To move gradually, the look has to remember where it was.

## 5. Remember between frames

A fragment shader forgets everything after each frame.
A **buffer** keeps numbers, and a **compute step** updates them at a steady 60 times a second.

Use them to ease the lines into new space, and to leave a trail that falls slowly after each note.

**`look.toml`**

```toml
settle_s = 3
buffers.State = 776
step = [{ comp = "step.comp" }]

[params]
low = "#ff9a4d"
high = "#4db8ff"
reach = 0.3
```

This step touches four files. The preview reports errors until all of them are saved, then carries on.

**`state.glsl`** (new) names the numbers to keep. Both shaders include it.

```glsl
layout(std430) buffer State {
    vec2 room;
    vec2 line[48];
    vec2 wake[48];
};
```

**`step.comp`** (new) runs once for each of the 48 bands.

```glsl
#version 430
#include "lab.glsl"
#include "state.glsl"
layout(local_size_x = 48) in;

void main() {
    int i = int(gl_LocalInvocationID.x);
    line[i] = texelFetch(uGlide, ivec2(i, 0), 0).rg;
    wake[i] = max(line[i], wake[i] * exp(-2. * uDt));
    if (i > 0) return;

    vec2 goal = vec2(reach);
    for (int n = 0; n < uCount; n++) {
        vec4 w = uWindows[n];
        goal = min(goal, max(vec2(w.x, 1. - w.x - w.z), 0.));
    }
    room = uStep == 0 ? goal : mix(goal, room, exp(-6. * uDt));
}
```

**`main.frag`** now reads the buffer instead of the sound.

```glsl
#version 430
#include "light.glsl"
#include "state.glsl"
in vec2 uv;
out vec4 color;

void main() {
    int side = uv.x < .5 ? 0 : 1;
    float edge = min(uv.x, 1. - uv.x);

    float band = clamp(uv.y * 48. - .5, 0., 47.);
    int i = min(int(band), 46);
    float level = mix(line[i], line[i + 1], band - float(i))[side];
    float trail = mix(wake[i], wake[i + 1], band - float(i))[side];

    float light = exp(-uSize.x / 6. * abs(edge - room[side] * level));
    light += .15 * exp(-uSize.x / 6. * abs(edge - room[side] * trail));
    vec3 tint = blend(lin(low), lin(high), uv.y);
    color = vec4(2. * tint * light, 0.);
}
```

**You'll see** the lines glide outward as windows leave. A faint second line hangs back after each loud note.

- **`776`** is the buffer size in bytes. A `vec2` is 8 bytes, and there are 97 of them here.
  - Too small a number gives an error that states the size you need.
  - Other types leave gaps, so stick to `float` and `vec2` until you've read about `std430`.
- **`exp(-2. * uDt)`** shrinks a value at the same speed whatever the step rate.
  - Use a bigger number for a faster fall.
- **`if (i > 0) return;`** leaves the one shared job, the window margins, to the first band.
- **`uStep == 0`** starts the lines in the right place instead of sliding in from zero.

## 6. Shape the light

So far there's one thin line and a lot of haze.
Give it a hot core, a dim body and some shade behind it, then turn the glow down.

**`look.toml`**

```toml
settle_s = 3
glow = 0.12
buffers.State = 776
step = [{ comp = "step.comp" }]

[params]
low = "#ff9a4d"
high = "#4db8ff"
reach = 0.3
```

**`main.frag`**

```glsl
#version 430
#include "light.glsl"
#include "state.glsl"
in vec2 uv;
out vec4 color;

// A cubic B-spline through the bands. Returns the line in x and its trail in y.
vec2 curve(float y, int side) {
    float band = y * 48. - .5;
    int i = int(floor(band));
    float t = band - float(i);
    vec4 weight = vec4(pow(1. - t, 3.), 4. - 6. * t * t + 3. * t * t * t,
                       1. + 3. * t + 3. * t * t - 3. * t * t * t, t * t * t) / 6.;
    vec2 sum = vec2(0.);
    for (int k = 0; k < 4; k++) {
        int n = clamp(i + k - 1, 0, 47);
        sum += weight[k] * vec2(line[n][side], wake[n][side]);
    }
    return sum;
}

void main() {
    int side = uv.x < .5 ? 0 : 1;
    float edge = min(uv.x, 1. - uv.x) * uSize.x;
    float unit = uSize.y / 1080.;

    vec2 at = curve(uv.y, side) * room[side] * uSize.x + 4. * unit;
    vec2 gap = edge - at;
    vec2 slope = vec2(dFdy(at.x), dFdy(at.y));
    vec2 away = abs(gap) / sqrt(1. + slope * slope) / unit;

    float core = exp(-away.x * away.x);
    float trail = .4 * exp(-away.y * away.y);
    float body = edge < at.y ? .04 * edge / at.y : 0.;

    vec3 tint = blend(lin(low), lin(high), uv.y);
    vec3 light = tint * (5. * core + trail + body);
    float shade = edge < at.y ? .6 : .6 * exp(-away.y / 12.);
    color = vec4(light, shade);
}
```

**You'll see** smooth curves with bright, almost white cores, colored halos and a darkened area behind them.

- **Glow comes from bright things.** Light can go above 1, and the brightest parts spread the most.
  - Raise the `5.` for a hotter core, or `glow` for a stronger haze around everything.
  - The default `glow` is 0.4, which suits a few small lights better than long lines.
- **Alpha is shade.** 0 leaves the wallpaper alone and 1 hides it.
  - Light can't show up on a white wallpaper, so a little shade keeps the look visible there.
  - The preview's wallpaper is dark, so check with `--wallpaper light` too.
- **`curve`** rounds off the corners between bands.
- **`slope`** keeps the line equally thick where it runs sideways.

Lines this thin need more pixels to judge, so add `--size 1920x1080` to the preview.

## 7. Come to rest

When the music stops, Otorama keeps drawing for `settle_s` seconds and then stops completely.
A resting look uses no GPU time, so you choose what stays on screen.

**`look.toml`**

```toml
settle_s = 4
still = "keep"
glow = 0.12
buffers.State = 776
step = [{ comp = "step.comp" }]

[params]
low = "#ff9a4d"
high = "#4db8ff"
reach = 0.3
```

Add `--tail 5` to the preview for five seconds of silence after the music.

**You'll see** the trails sink back until one quiet thread of color rests along each side.

`still = "keep"` holds the last frame. The default, `"clear"`, removes it, so fade to nothing first.
Make `settle_s` long enough for your slowest motion to finish, up to 10 seconds.
Here the trail shrinks to `exp(-2. * 4.)`, about 0.03% of its height, so nothing freezes halfway.
A kept frame doesn't follow windows until the music starts again.

## Put it on your desktop

Otorama looks for a `looks` folder beside its scene file.
Your look is already in `examples/looks/`, so save this as `examples/my-scene.toml`:

```toml
version = 2

[[stage]]
name = "desk"
look = "my-look"

[stage.params]
reach = 0.2
```

From an [Otorama checkout you've built](../README.md#run-an-example), run `./otorama --config examples/my-scene.toml`.
To keep your scene somewhere else, move the look with it, into a `looks` folder beside the scene file.

Looks need OpenGL 4.3, and window positions come from Hyprland.
Saving a file in the look updates the desktop, and a bad edit leaves the last good version running.
`[stage.params]` changes a setting for this screen without touching the look.
Add `output = "DP-1"` to the stage to choose one screen.

If the picture runs early on your speakers, [set a delay](../README.md#match-the-picture-to-playback).
A delay also lets Otorama hear ahead: from about 160 ms, `uGlide` becomes smoother and follows the sound without lag.
Preview that with a value such as `--ahead 381`, which suits one TV with a long audio delay.

## What makes a look good

**Compose for the gaps first.**
Tiled windows leave very little showing.
One 4K desktop, for example, has 124 pixels free on the left, 90 on the right, 85 at the top, 27 at the bottom and 20 between windows.
That's about a tenth of the screen, and it's where the look spends most of its day.
Make it beautiful there, then let an empty desktop show the same object at full size in the same place.

**Let sound cause things, instead of just making them brighter.**
Decide what each part of the music does.
A good test is whether someone with the sound off could guess the kind of song.

- **Bass** can push, bend or carry weight, while treble can be small and quick.
- **Stereo** can give each side its own life, as it does here.
- **A build** (`uBuild` above 0) can gather or tighten something over seconds.
- **A hit** (`uHit`) can start something that then plays out by itself.
  - Busy music hits many times a second, so wait a moment before starting another.
  - Only passes in the `draw` list can read `uHit`. A compute pass there can store it.

**Give heavy things weight.**
They ease in, and they never jump or stop dead. Only small bright things should answer at once.

**Make quiet lovely too.**
Play a soft piano piece as well as your loudest song, then watch the silence after it.
If the picture is only good at full volume, work on the still frame before adding motion.

**Finish by taking something away.**

## Where to go next

- **[`bars`](../examples/looks/bars/)** is the one to copy for a classic spectrum.
  - You can restyle its two side strips and corner ring from `look.toml` alone.
- **[`corona`](../examples/looks/corona/)** shows how far this goes, with thousands of light strands that wrap around your windows.
- **[Look format](look-format.md)** lists every setting, input and limit.

To see what your look costs at 4K, run:

```bash
./studio/render my-look song.flac --length 4 --windows empty --paced
```

The one you just built takes about 1 ms per frame on a Radeon 8060S integrated GPU, out of the 16.7 ms available at 60 Hz.
If yours is too slow, `scale = 0.5` in `look.toml` draws a quarter of the pixels and enlarges the result.
