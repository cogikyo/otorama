# Otorama

Otorama draws music behind your windows on Wayland.
It follows the default PipeWire output, lets clicks through and rests or slows down when the sound settles.

## Run an example

On Linux, install [Blood 0.0.30](https://github.com/anomalyco/blood/releases/tag/v0.0.30), Clang 16+ (18+ on arm64), Git and the development libraries in [package.blood](package.blood).
You need a compositor with `wl_compositor` v3 and `zwlr_layer_shell_v1`, plus EGL and OpenGL 4.3 core with robust access and reset notification.
Hyprland supplies window positions and the SDR blending used for glow.

On Arch Linux, these packages supply the libraries in `package.blood`:

| Linker names                    | Arch package   |
| ------------------------------- | -------------- |
| `wayland-client`, `wayland-egl` | `wayland`      |
| `dl`                            | `glibc`        |
| `EGL`, `OpenGL`                 | `libglvnd`     |
| `png16`                         | `libpng`       |
| `pipewire-0.3`                  | `libpipewire`  |
| `atomic`                        | `libatomic`    |
| `systemd`                       | `systemd-libs` |

Build at the repository root, play music and run:

```sh
blood pkg fetch
blood build -o otorama
./otorama
```

Without a user config, [the default scene](examples/config.toml) plays Corona on every screen.
Press Ctrl+C in this terminal to stop Otorama.
Keep `examples/` beside the executable, or put its contents under `share/otorama/` next to the `bin/` directory.

For a local Arch package, use `base-devel` and `blood-lang-bin` 0.0.30, then run `blood pkg fetch` and `makepkg -D packaging/arch` at the repository root.
The [PKGBUILD](packaging/arch/PKGBUILD) builds the current Git commit and ignores uncommitted edits.

## Switch looks

In another terminal:

```sh
./otorama ctl looks
./otorama ctl look bars
./otorama ctl set bars left_color '#ff7f50'
./otorama ctl reload
```

`look NAME` switches every selected screen.
`set LOOK PARAM VALUE` changes a number or color on an active look.
`ctl look` loads settings from disk and pins the look until `ctl reload`.
`reload` returns to your saved scene.
None of these commands writes a file.

`ctl hide` removes every layer and stops capture.
Run `ctl show` to resume before using `ctl look` or `ctl reload`. Both commands fail while hidden.
Start with `--hidden` if your lock manager decides when to show the desktop.
Only one host can run per private, user-owned `$XDG_RUNTIME_DIR` (0700).

## Wallpaper mode

Run `./otorama --wallpaper --config PATH` to place a trusted full-screen scene on the Wayland `background` layer (level 0, namespace `otorama-wallpaper`).
Normal launches use the `bottom` layer (level 1, namespace `otorama`).
`--wallpaper` requires an explicit `--config PATH`, fails if that file is missing instead of falling back to Corona, and fixes the mode until the host exits.

Because the scene sits on level 0, a lock screen that allows `background` and rejects levels 1–3 can keep showing it while ordinary visuals on level 1 stay hidden separately.
A mapped `[widget]` still uses level 2 (`top`, namespace `otorama`), so a scene with a widget still requires hiding before that lock check.

Pointer opt-in, `ctl set`, `ctl delay`, `ctl reload`, `ctl looks`, `ctl hide`, `ctl show`, `ctl events` and saved file edits keep working.
`ctl look NAME` fails without changing the scene.
Only one host can run per `$XDG_RUNTIME_DIR`, so stop the wallpaper host before starting Otorama normally to try other looks.

## Save a scene

Use `$XDG_CONFIG_HOME/otorama/config.toml` (normally `~/.config/otorama/config.toml`), or run `./otorama --config PATH`.

```toml
look = "corona"
outputs.DP-1 = "bars"
delay_ms.snapcast = 381
colors.accent = "#6380ec"
params.bars.left_color = "accent"
params.corona.wall_luma = 0.08
```

`look` is the default for screens without an exact match in `outputs`.
On Hyprland, run `hyprctl monitors` and use the name after `Monitor`, such as `DP-1`.
Omit `look` to draw only on named screens.
Settings in `[params.NAME]` follow the look across screens.
Use `palette = "palette.toml"` to load `name = "#RRGGBB"` pairs from a file that overrides `[colors]`.

Otorama checks `looks/NAME/` beside your config before the bundled [looks](examples/looks/).
It watches the scene, palette and active looks, including files replaced on save.
With [automatic selection](#choose-looks-by-song), it also watches the listed looks' manifests.
A bad edit leaves the last good scene running and prints an error.
Successful file reloads clear temporary settings but keep the live look selection until `ctl reload`.

### Limit the frame rate

By default, Otorama follows each screen's refresh rate.
To draw less often, add `max_fps = 30` at the top of the scene file.
Use an integer from 30 to 240. At 30 fps, motion looks less smooth.
Add, change or remove the setting and save to try it without restarting the look.

Otorama spaces pictures by a whole number of refreshes on each screen.
It chooses the fastest rate that stays within the limit, allowing 1% over.
For example, `max_fps = 60` on a 144 Hz screen gives 48 fps, one picture every three refreshes.
The first picture, edits and the clear at rest can come early.
The cap leaves playback, speaker delay and the look's [fixed steps](docs/look-format.md#clocks) unchanged.

### Dim the picture behind windows

On Hyprland, add this to the end of your scene to dim the picture and limit its frame rate while you work:

```toml
[calm]
max_fps = 30
opacity = 0.5
```

Each screen dims when a visible window overlaps it, even if you focus another screen.
The picture returns to full strength and its usual rate when the last window leaves.
At `0.5`, the light and shade fade to half strength in half a second.
A resting picture stays as it is until sound or an edit wakes it.

Both settings are required.
Use a whole number from 30 to 240 for `max_fps` and a number above 0 through 1 for `opacity`.
The lower of the two [frame limits](#limit-the-frame-rate) applies if you also set `max_fps` at the top of the file.
Remove `[calm]` and its settings to turn it off.

## Match the picture to playback

Omit `target` to follow the default sink, or set `target = "example.sink"` to wait for one exact PipeWire node.
Find sink names with `wpctl status -n`.
Quote names with dots, for example `delay_ms."example.sink" = 90`.

The delay sets a visual target from capture in whole milliseconds (0–750, default 0).
It has no effect on playback.
Play spaced clicks and raise the delay if the picture comes early.
Try `./otorama ctl delay 90` for the active sink or `./otorama ctl delay example.sink 90` for a named route, then save the best value in the scene.
Recheck after changing the audio route or buffer size.

To draw something new, see [Make your own look](docs/looks.md), the [format](docs/look-format.md) and the [preview studio](studio/README.md).

## Remember drops

Song memory is off by default.
It lets a custom look [build up to a drop](docs/look-format.md#sound) on a later play.
The bundled looks don't read `uDrop`.

**This keeps a private listening history on disk.**
Otorama stores up to 500 maps of 64 KiB each in `$XDG_CACHE_HOME/otorama/songs` (normally `~/.cache/otorama/songs`).
Only your user can access the folder (0700) and files (0600).
Each map contains drop times, an energy score and four energy levels per tenth of a second.
It contains no audio, titles, artists, URLs or play dates.
Someone who knows the player, URL, title, artist, album and length can check the hashed filename for a match.
File times can reveal when you listened.

To opt in, add this to the end of your [scene](#save-a-scene):

```toml
[songs]
player = "spotify"
```

Use the exact part of your player's MPRIS bus name after `org.mpris.MediaPlayer2.`.
Otorama reads that player only and disconnects while hidden.
It never starts the player, controls playback or fetches cover art.

Start Otorama before playback and use the same audio output as the player.
Play a song of 1 to 20 minutes from start to finish without pausing, skipping, seeking, changing audio outputs or losing capture.
On a later play, Otorama checks the live sound against the map before it predicts a drop.
Other sounds on the same output can interfere.
Another full listen can replace a mismatched map.
When the cache fills, the least recently used map goes first.

To stop remembering, remove `[songs]` and its settings.
To forget all songs, stop Otorama and delete the `songs` folder.

### Choose looks by song

Set a default `look` in the scene.
In the same `[songs]` table, list 2 to 16 existing looks from calm to loud:

```toml
[songs]
player = "spotify"
looks = ["ink", "koi", "corona"]
```

When a different song starts, Otorama checks the opening sound against its saved map.
The map's energy score measures how close the song stays to its own loudest passages on average.
Higher scores pick looks farther down the list.
Turning up the volume won't change the choice.

The current look stays on a first listen, repeat, seek or mid-song start.
It also stays if the sound doesn't match or the new look isn't ready in the first two seconds.
Even on a familiar song, a busy GPU or first-time shader compilation can leave too little time for the first automatic switch.

The look can also stay if the delay between the player's clock and the captured sound has shifted by more than about 100 ms since the map was saved.
Familiar songs sometimes miss a change for reasons we haven't identified.

Only screens using the default `look` switch automatically.
Screens named in `outputs` keep their looks, and automatic switches preserve `ctl set` and `ctl delay`.
Use `ctl look NAME` to take over all selected screens and `ctl reload` to return to the scene.
Omit `looks` to remember drops without switching.

### Choose colors by song

Add `palettes` to `[songs]` to change [album colors](docs/look-format.md#album-colors) on all screens.
**Enabling `[songs]` keeps a [listening history](#remember-drops) on disk.**
`palettes` works independently of `looks` and needs no default `look`.

```toml
[songs]
player = "spotify"
palettes = ["calm.toml", "loud.toml"]
```

Use two paths relative to your scene file.
Give each file exactly five `#RRGGBB` colors, `album0` through `album4`, in any order.
For example, in `calm.toml`:

```toml
album0 = "#101d39"
album1 = "#315791"
album2 = "#3b9da6"
album3 = "#88d9bc"
album4 = "#e3f6dd"
```

Otorama starts with the scene's album colors.
When the live sound matches a saved song, even partway through, the colors glide to the chosen palette over four seconds.
Lower [energy scores](#choose-looks-by-song) select the first file, higher scores the second.
A first listen, mismatch, pause or seek alone leaves the current choice in place.
Otorama watches both files and applies edits immediately.
Removing `palettes` restores the scene's colors.

Only Corona, Slipstream, Sand and Lightwell use album colors, and Lightwell uses them only to tint its warm light.
Corona keeps a `ctl set` value for `vag_blu_1` but ignores it while the album colors differ from the [built-in defaults](docs/look-format.md#album-colors).
Colors keep following songs under `ctl look` without changing looks, parameters or speaker delay.
