# Otorama

Otorama turns PipeWire playback into click-through Wayland visuals.
The name joins 音 _oto_ (sound) and Greek ὅραμα _hórama_ (sight): “seeing sound”.
The reference desktop runs Arch Linux and Hyprland at 3840×2160, 60 Hz.

## One host

Write the host in Blood 0.0.30 under the [Unlicense](UNLICENSE).
Use narrow `extern` services for PipeWire, Wayland, EGL, desktop OpenGL, PNG decoding and D-Bus through libsystemd.
Keep look-specific logic in GLSL 4.30 core and data in look folders.
The [scene](README.md#save-a-scene) selects one look per screen.
One compiled plan can serve multiple outputs, each with its own clocks, storage and frame callbacks.

Use robust OpenGL access and reset notification, surfaceless contexts, RGBA8 windows and swap interval zero.
On context loss disable the offending look and rebuild once.
Treat look folders as trusted local shader code: resource limits cannot bound loops or prevent a GPU hang.

## Sound and motion

Capture one passive, verified sink monitor. Never fall back to a microphone.
Follow the default or wait for the pinned `target`.
Copy stereo samples and timestamps into bounded storage in the PipeWire callback without allocating, waiting or running transforms.
Reset history and look state on a route change, loss or clock reversal.

At 48 kHz, analyze 192 bands every 240 samples.
Compute the separate 96-band detail grid every 256 samples only when a look needs it.
Keep enough history for the configured visual delay and catch-up steps.
Each output subtracts the delay beyond one refresh from capture time to estimate speaker time.
Never delay playback.
Silence advances the sound clock even if PipeWire stops sending.

Use the [look format](docs/look-format.md) for pass order, sound inputs, limits and rest.
Follow each screen's refresh rate unless the scene sets [a frame limit](README.md#limit-the-frame-rate).
Space pictures by whole refreshes without changing speaker time or the fixed step rate.
Run at most four fixed steps per batch, including batches between pictures.
If more are due, discard the backlog and run one step at the current speaker time.
After `settle_s`, clear once or keep the last picture and stop drawing and polling windows, or keep drawing at a numeric `still` rate (10–60 fps).
A numeric `still` look runs continuously in silence, polls Hyprland at rest only for its own window inputs or `[calm]`, keeps its state across audio route or delay changes, and pauses on its pending frame callback when a screen sleeps.
Wake for sound, edits, commands or display changes.
Background looks that read `uPointer` or `uPointerInfo` also wake and hold full rate while the primary button is held and for `settle_s` after the last pointer event, measured on monotonic time without audio delay.

With [song palettes](README.md#choose-colors-by-song), wait for the opening or ongoing audio matcher to confirm a saved map, even mid-song without a drop.
Use the same split as two automatic looks: scores 0–178 choose the first palette and 179–255 the second.
Keep the scene's album colors until the first match, then hold the last choice between matches.
Share one four-second [album color glide](docs/look-format.md#album-colors) across screens, independent of look switches and speaker delay.
Retarget from the current colors and count elapsed time at rest without extending `settle_s`.

## Desktop

Use a full-screen `bottom` layer (level 1) with namespace `otorama`, exclusive zone −1, no keyboard interaction and an empty, non-null input region by default.
With `--wallpaper --config PATH`, require an explicit trusted scene file, fail if that file is missing, fix wallpaper mode at launch, and place the full-screen surface on the `background` layer (level 0) with namespace `otorama-wallpaper`.
Keep widgets on the `top` layer (level 2) with namespace `otorama` in both modes.
When a background look reads `uPointer` or `uPointerInfo`, opt into background pointer input with a null input region, bind `wl_seat`, and set the default cursor shape on enter through `wp_cursor_shape_manager_v1` when available.
Wait for `configure` before the first buffer.
Respect each screen's scale, rotation, refresh and hotplug events.
Release EGL surfaces before Wayland windows.

On Hyprland SDR, output emitted color in RGB and the fraction of wallpaper to block in alpha.
The compositor adds the color to the unblocked wallpaper.
There is no HDR fallback.

Hyprland reports window destinations, not exact visible bounds.
Give looks estimated positions and conservative coverage during animations.
Only settled tiles can reach full coverage. Floating windows can move between polls.
Report zero windows to looks on other compositors or when the data is stale.

With [calm](README.md#dim-the-picture-behind-windows) enabled, dim and cap each screen while any visible Hyprland window overlaps it.
Use the same window reports as the look, regardless of focus, and keep the last valid decision if reports stop.
Apply opacity to the final color and shade after the look crossfade.
Window changes never wake a resting picture.

## Live changes and locking

Compile and upload on a shared worker context while the desktop keeps playing.
Apply the latest valid scene between frames.
Keep compatible state across edits and crossfade a look change from the last graded picture.
Discard a failed candidate and report its source location.
Reject an invalid initial scene.

Serve [controls](README.md#switch-looks) on a private, same-user Unix socket.
In wallpaper mode, refuse `ctl look NAME` without changing the scene and keep the other controls and file reloads working.
**`ctl hide` must remove every layer before acknowledging success.**
Confirm with a Wayland sync callback after destruction, independently of shader work and window queries.
While hidden, hotplug, edits and pending switches must not remap anything.
Hide succeeds on verified absence; an unresponsive host must fail within 500 ms.

An explicit server error from `ctl set` or `ctl show` means the change did not apply; a `ctl hide` error leaves unmap unconfirmed, and client timeouts or disconnects leave the outcome unknown.
Once applied, `ctl set` and `ctl show` wait up to 350 ms each for widget input routing to settle, then acknowledge `ok` while routing keeps converging on sleeping or unconfigured outputs.
`ctl events` requires a confirmed Wayland sync barrier before emitting `ready`, failing with an error and freeing the listener slot if that barrier misses its 350 ms deadline.
Once that barrier confirms, `ctl events` acknowledges `ready` on settle or at its 350 ms deadline while keeping the sole listener active.

## Desktop integration

Keep ordinary visuals on `bottom` (level 1) hidden on lock, during sharing or when the active power profile disables visuals.
Quickshell's lock check rejects layers at levels 1–3 on the focused screen, including `bottom` (level 1) and any mapped widget on `top` (level 2).
A `--wallpaper --config PATH` scene without a mapped widget uses only `background` (level 0, namespace `otorama-wallpaper`), so it can stay visible on a clear lock while ordinary visuals stay hidden separately.
Wait for hide before the lock check whenever a level 1–3 layer is mapped, and keep any separate lock visualizer independent.
Only one host runs per `$XDG_RUNTIME_DIR`, so stop the wallpaper host before starting a normal host to try other looks.

Use private headless compositors and audio sinks for comparisons, including responsiveness under load, click-through, timing, resource use and idle.
Get approval before testing on the real desktop or changing its configuration.
Retain the GLava presets and feed for rollback.
Beta requires usage and calibration docs, example scenes and looks, and an Arch package that installs `UNLICENSE`.
