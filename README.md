# otorama

otorama is a click-through audio visualizer for Wayland.
One Blood host analyzes PipeWire playback for every view.
Place views in TOML and draw them in GLSL ES 3.00.

## Run an example

On Linux, install [Blood 0.0.21](https://github.com/anomalyco/blood/releases/tag/v0.0.21), Clang 16+ and Git.
Install development packages for the [link libraries](package.blood): `wayland-client`, `wayland-egl`, `dl`, `EGL`, `GLESv2`, `pipewire-0.3` and `atomic`.

Your compositor must provide `wl_compositor` v3+ and `zwlr_layer_shell_v1`.
EGL must support OpenGL ES 3, surfaceless contexts, RGBA8 windows and swap interval zero.
Only one host can run per private, user-owned `$XDG_RUNTIME_DIR` (0700).

Play audio through the default PipeWire sink and run from the checkout:

```sh
blood pkg fetch
blood build -o otorama
./otorama --config examples/costello.toml
```

- [Costello](examples/costello.toml) puts blue side bars and a corner ring on the `top` layer at 4K.
- [Tide](examples/tide.toml) draws a continuous stereo ribbon along the bottom, below your windows.
- [Chimes](examples/chimes.toml) hangs a small mobile at the top, also below windows, with beads for live levels and pins for held peaks.

## Edit live

In a second terminal in the same checkout, turn Costello’s left bars coral:

```sh
./otorama ctl set left color '#ff7f50'
```

`ctl set VIEW PARAM VALUE` accepts only existing `[view.params]` names and matching types.
Quote colors so the shell keeps the `#`. Edit the TOML to keep the change.

Save the TOML or a referenced shader to reload the whole scene, or run `./otorama ctl reload`.
The host rejects `set` during reload and clears **all** temporary edits on success.
Config, shader and parameter errors go to stderr.
The host exits on an invalid first load but keeps the last good scene on a failed reload.

`./otorama ctl hide` removes the views and stops capture.
`./otorama ctl show` resumes both.
Use `--hidden` to start hidden. There’s no automatic screen-lock integration.
Press Ctrl+C in the first terminal before starting another scene.

## Draw your own spectrum

Save both files in `~/my-scene/` and run `./otorama --config ~/my-scene/config.toml`.
Shader paths must be relative to the TOML file, so keep the examples’ `../shaders/` layout if you move them.

Without `--config`, otorama reads `$XDG_CONFIG_HOME/otorama/config.toml` if `XDG_CONFIG_HOME` is absolute, otherwise `$HOME/.config/otorama/config.toml`.

**`config.toml`**

```toml
version = 1

[[view]]
name = "strip"
shader = "strip.frag"
layer = "top"
anchor = "bottom"
width = 0
height = 96

[view.params]
color = "#35d6be"
opacity = 0.7
```

**`strip.frag`**

```glsl
uniform vec3 color;
uniform float opacity;

vec4 paint(vec2 pixel) {
    if (pixel.y < 3.0) return vec4(vec3(1.0), hit);
    int i = min(int(pixel.x / resolution.x * float(BANDS)), BANDS - 1);
    vec2 stereo = bands[i];
    float height = max(stereo.x, stereo.y) * resolution.y;
    return vec4(color, resolution.y - pixel.y < height ? opacity : 0.0);
}
```

The host supplies `#version`, `main` and these inputs:

- `pixel` is the physical pixel center from the view’s top left, with `y` increasing down.
  `resolution` is the full view size even when clipped.
- `bands` holds 96 (`BANDS`) stereo levels from 30 Hz to 8 kHz, low to high.
  Each `vec2` ranges from 0 to 1, left in `.x` and right in `.y`.
  Replace `bands[i]` with `peaks[i]` to see held peaks.
- `hit` is a short 0–1 pulse on sudden sounds. It lights the white line above the bars.
- `time` and `dt` give seconds since startup and since the last draw.
  Neither drives idle redraws.

Return straight RGBA in 0–1 from `paint`. The host multiplies RGB by alpha.

The host reserves the input names above plus `scale`, `clip_offset` and `buffer_height`; don’t redeclare them or put them in `[view.params]`.
Match `[view.params]` exactly to the shader’s active custom uniforms.
Use a finite number for `float` and `"#RRGGBB"` or a color name for `vec3`.
Remove the parameter if the compiler drops an unused uniform.

## Share colors across views

In [Costello](examples/costello.toml), replace each `color = "#6380ec"` with `color = "accent"` and add this table once:

```toml
[colors]
accent = "#6380ec"
```

To follow your wallpaper, have [matugen](https://iniox.github.io/docs/matugen/templates/) write `palette.toml` beside the scene from this template:

```toml
accent = "{{ colors.primary.default.hex }}"
```

Once the file exists, put `palette = "palette.toml"` just after `version = 1`.
Use a path relative to the scene or an absolute path.
The file accepts only `name = "#RRGGBB"` pairs and overrides matching names in `[colors]`.
Saving or replacing it recolors the views without recompiling shaders.
For `ctl set`, keep using `#RRGGBB`.

## Place and tune a view

Give each `[[view]]` a unique name.
Set `output` to an exact Wayland name such as `"DP-1"` or `"*"` for all screens (default).
`layer` controls stacking: `background`, `bottom` (default, below windows), `top` or `overlay`.

Set `anchor` to a corner such as `top-left` (default), an edge or `center`.
Use whole physical pixels for `width`, `height`, `x` and `y`.
Positive offsets always move right and down, so `y = -20` lifts a bottom strip.
Only `top` and `bottom` allow `width = 0` to span the screen; only `left` and `right` allow `height = 0`.

**Tune motion** in `[[view]]`, before `[view.params]`, then save.
The bars start moving on the first frame that sees a hit.
The times below describe the spring’s response in `bands`, before the shader shapes the bars.

- `attack_ms = 96`: time to reach 90% of a sustained level from rest.
- `release_ms = 220`: about how long a full band takes to fall to 10% after the signal stops.
- `smooth = 1`: blend two neighbors on each side of a band, separately for each channel.
  Costello’s strips use `0.75`. Try `0.5` for more distinct notes or `0` for no blend.

Set either time to zero for an immediate rise or fall.
These settings don’t change `delay_ms`.

**Tune levels** in the same table.
`gain_db` defaults to 0. Raise it for taller bars.
`tilt_db` defaults to +1.5 dB per octave above 1 kHz, with an equal cut below.
The host maps the adjusted range from −60 to −14 dBFS to 0–1.
Set `auto_gain = true` to add a shared gain correction that turns down loud peaks and slowly boosts quiet passages.
It’s off by default so a loud chorus keeps its contrast with a quiet verse.

In Costello’s `[view.params]`, `reach` sets the fraction of available width or spoke length a full bar uses.
On the side strips, `contrast = 0.65` opens valleys between nearby notes.
Set it to 0 to see the unadjusted curve.
`gradient = 1.9` adds 1.9 times the base color across that distance, starting at 0.58 times the color at the root.
Keep `gradient` the same when you resize a view.

## Match the picture to playback

`target` selects one PipeWire playback sink for **all** views.
Omit it or use `target = ""` to follow the default.
If a pinned sink disappears, otorama waits for it instead of switching sinks.

To pin a sink, insert this block after `version = 1` and before the first `[[view]]`.
Replace both `example.sink` strings with the exact `node.name` under **Audio → Sinks** in WirePlumber’s `wpctl status -n`.

```toml
target = "example.sink"

[delay_ms]
"example.sink" = 0
```

`delay_ms` sets the **visual** delay target from capture in whole milliseconds (0–750).
It never delays playback.
Each sink has its own setting, even when following the default.
Unlisted sinks use zero.

Start at zero and play spaced clicks at a comfortable volume.
If the white line in `strip.frag` flashes early, raise the delay in small steps.
If it flashes late, lower it toward zero. Save after each change.
Recheck after changing the audio route or buffer size.

See [Blood notes](blood-notes.md) for how the host analyzes stereo audio and times each view.
