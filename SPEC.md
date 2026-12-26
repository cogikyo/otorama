# otorama

otorama is a Wayland music visualizer that turns system audio into transparent, click-through desktop overlays.
The name joins 音 _oto_ (sound) and Greek ὅραμα _hórama_ (sight): “seeing sound”.

This working specification describes how one host can replace three GLava windows and analyze audio once for all views.
Aim for smoother motion and faster hits than GLava, lower resource use and live shader edits.
Support any compositor with [wlr-layer-shell](https://wayland.app/protocols/wlr-layer-shell-unstable-v1).
Hyprland is the desktop target; its extensions are optional.

Write original code under the [Unlicense](UNLICENSE).
X11 support and compatibility with GLava shaders or `#request` files are out of scope.
Version the TOML format and shader inputs from the first release; both may change incompatibly during 0.x.

## The three views to match

The [reference desktop](https://github.com/cogikyo/dotfiles) runs Arch Linux and Hyprland at **3840×2160, 60 Hz, scale 1**.
These are the original rectangles in physical pixels, measured from the top left, before clipping.
The `AMPLIFY` gains below, six-frame average, smoothing factor 0.027 and gravity steps (7 for the edges, 11 for the ring) are GLava reference settings only.

| View        | GLava preset | x, y       | Width × height | Gain |
| ----------- | ------------ | ---------- | -------------- | ---: |
| Left edge   | `bars_rc`    | 1, 195     | 120 × 2110     |  231 |
| Right edge  | `bars_r_rc`  | 3740, 316  | 100 × 1924     |  130 |
| Corner ring | `radial_rc`  | −200, −200 | 400 × 400      |  117 |

Draw **2 px bars with 2 px gaps** growing inward from each edge.
Each half carries one channel, with bass at the ends and treble in the middle.
Swap the channels on the right edge.
Taper the lowest 15% and highest 25% of each half with exponent 2.2.
At the bottom of the screen, clip 145 px off the left strip and 80 px off the right strip without rescaling either frequency map.

The full ring has **180 spokes**: `radial/1.frag` reads the system `NBARS`, ignoring the preset’s `NBAR` of 80.
Make the count editable.
Use a 90 px radius, 3.5 px spokes, rotation π/1.75 and no base circle.
Only a quarter of the ring is visible.

Keep the blue `#6380ec` gradient that brightens toward the tips.
Set `reach` to 1 on the left, 0.85 on the right and 0.8 on the ring.
Measure depth as a fraction of that reach, using the full unclipped width for bars and the space outside the radius for spokes.
Multiply the color by `0.58 + gradient * depth` with `gradient = 1.9` in all three views.
Use Catmull–Rom interpolation between band centers.
The strips use `smooth = 0.75`, which spreads a note by about 2.4 bar pitches on the left and 2.2 on the right (one standard deviation).
To separate notes in a dense mix, compare the interpolated height with the mean of the nearest 17 bands.
Add `contrast * (0.8 * height - mean)` with `contrast = 0.65` on the strips only.
Clamp to 0–1 and raise the result to the power 1.4 before scaling by reach.

Light the tips briefly on transients, with no permanent glow or idle animation.
Let users adjust geometry, color, motion and tip light independently per view.
Turn tip accents off for the baseline comparison.

## One Blood host

Target Blood 0.0.21 for the whole host.
Call installed Linux libraries through narrow `extern` services for PipeWire, Wayland, Wayland EGL, EGL, OpenGL and PNG decoding.
Do not add a handwritten native helper.
Keep listener state alive until callbacks have stopped, and release each EGL surface before its Wayland window and display.

Version 1 uses a GLES 3 context for the original views.
The driver can compile editable **GLSL ES 3.00** directly, so shader authors need no separate compiler or translation step.
Blood’s `pkg/gpu` supplies host primitives, not a graphics backend.

Version 2 runs [look folders](examples/stage.toml) on desktop OpenGL 4.3 core with robust buffer access and reset notification.
Each output gets its own full-screen stage, with optional lower-resolution rendering and bilinear upscaling.
On **Hyprland SDR**, the finish writes emitted color in RGB and the fraction of wallpaper to block in alpha.
The compositor adds the color to the unblocked wallpaper, so light with zero shade can brighten a dark wall without dimming a white one.
There is no HDR fallback.

## Audio time and playback sync

Use one native PipeWire input stream with `stream.capture.sink=true` for the sink tap, `node.passive=true` to let the sink sleep and `stream.monitor=true` to avoid affecting peer latency.
Prefer raw pre-volume ports (`monitor.channel-volumes=false` by default), but never change sink settings to force this.

Follow the default sink or pin a specific sink with `target.object`.
Verify the route and never fall back to a microphone.
On disconnect, discard stale samples and wait for the selected sink.
On a route change, clear old history and switch timing profiles.

The capture callback copies timestamped samples into a bounded, preallocated ring and returns the PipeWire buffer.
Never wait, allocate or run transforms there.
Run analysis separately at the audio hop rate, sharing one monotonic timeline across capture, analysis and presentation.
Keep bounded, timestamped analysis history covering the configured offset and the interval between paints.

Calibrate **one visual presentation target per sink** in milliseconds from capture, keyed by sink node name.
Count analysis and display time toward the target and wait only for the remaining interval.
Use zero correction for unknown sinks and intrinsic latency tests.
Never delay playback.

On the reference desktop, `glava-feed` uses `pw-loopback -d 0.381` on the `snapcast` route.
That **381 ms** is intentional compensation in the legacy feed, before GLava’s own lag.
It measures neither acoustic delay nor app latency and is not an otorama default.
Capture the sink directly rather than stacking delays on the feed.
[PipeWire timing](https://docs.pipewire.org/page_latency.html) alone cannot establish when sound reaches the listener.
Use a click track and slow-motion video to set the target manually and recalibrate after route or buffer changes.

## Spectrum and motion

Long windows separate nearby bass frequencies but spread a sharp hit over time.
Use multiple window lengths as in [CAVA](https://github.com/karlstav/cava) 1.0.0.
For 48 kHz stereo `f32`, take a hop every 256 sample frames.
Run the 512-point radix-2 FFT from `pkg/audio` at five sample rates, halving the rate at each stage.
This gives the longest window the duration of 8,192 input frames.
Normalize for the squared Hann window and FFT length before converting to dBFS.

Keep 96 logarithmic bands per channel from 30 Hz to 8 kHz, about one semitone apart.
Blend adjacent FFT stages around the one that puts the band center near bin 58.
Use the longest window below 337.5 Hz and the shortest above 5.4 kHz.
In the bass the window still limits which notes can separate.
Apply `gain_db` (default 0) and `tilt_db` (default +1.5 dB per octave relative to 1 kHz) to the measured peaks.
Map −60 to −14 dBFS linearly to 0–1 and clamp outside that range.
With `auto_gain = true`, add the shared correction toward a −20 dBFS peak, cutting up to 6 dB in 600 ms and boosting up to 6 dB in 11 s during playback.
Leave it off by default to preserve changes in loudness.

Give each surface **its own read position** in the shared history.
Subtract the part of the sink delay that exceeds one display period from the current time.
Never read ahead of that cutoff.
Take the maximum in each band over the new hops so a short hit can move the bars on the first frame.
Between batches, keep the last sample for one audio block plus 8 ms for delivery jitter.
After a missed paint, ignore spectrum data more than one display period older than that limit.

Blend each target with its neighbors on the same channel using weights `[1, 4, 6, 4, 1] / 16`, repeating the end bands at the boundaries.
`smooth` mixes the original target (0) with this weighted result (1, the default).
Advance each band’s envelope and spring once per paint by elapsed time.
On waking from rest, use one display period for the first step.

The envelope catches rises immediately and decays exponentially with a small downward bias so it reaches zero.
A critically damped spring follows the envelope.
Store its two stages as levels so a fast rise cannot carry excess speed into a slower fall.
`attack_ms` (96) sets the time to reach 90% of a sustained step.
`release_ms` (220) sets the approximate time for the envelope and spring together to fall from full scale to 10%.
Zero makes that direction immediate.
Hold peak caps for 500 ms, then lower them at a rate of one unit per 750 ms.
Keep `hit` independent of the spring and let a full pulse decay over 120 ms.

Use [Kwybars 0.3.1](https://github.com/naurissteins/Kwybars/tree/0.3.1) as a reference for detecting hits and silence.
After sustained silence, skip FFTs while a cheap level check listens for new audio.
Finish pending hits and decays even if playback stops without a final silent buffer, then stop requesting frames and drawing.
Wake on audio, configuration, control or display events without an idle animation clock.

## Surfaces and placement

A view binds a shader and typed parameters to selected outputs.
Place it on any edge with thickness and margins, or at a point with a size.
Create one layer surface per view per selected output, defaulting to `bottom` above the wallpaper and below windows.
Allow a layer override per view.

Set namespace `otorama`, exclusive zone `-1` and no keyboard interactivity.
Pass a **non-null, empty `wl_region`** for input; null makes the whole surface accept input.
Commit without a buffer, wait for `configure` and acknowledge its serial before the first buffered commit.
Use premultiplied alpha and draw at most once per surface frame callback after the initial paint.
Callbacks give permission to draw, can stop while hidden and never drive the audio clock.

Clip to the output before allocating the buffer so narrow strips do not shade a full 4K screen.
Convert physical pixels to surface coordinates at each output’s scale and recompute on resize, scale change or hotplug.
Preserve the unclipped origin in the shader: only 200 × 200 px of the ring are visible, but its center stays at the screen corner.

## Live shaders and controls

Each TOML view names its shader file, placement, outputs, layer and typed parameters.
Use [WayVes](https://github.com/Roonil/WayVes) v1.4.1 as a reference for live parameters.
Apply value changes without recompiling the shader.
Expose `hide`, `show`, `reload` and `set` over a local control socket via `otorama ctl`.

**`ctl hide` must unmap or remove every desktop layer surface** and acknowledge only once the compositor has applied the change.
Transparent pixels still leave a mapped layer.
Nothing may remap a view while hidden, including hotplug and reload.

Watch the containing directories so atomic file replacements invalidate the right views.
Validate config and parameters, then compile and link changed shaders off the frame path.
At a frame boundary, swap in the latest edit only if the whole scene is valid, preserving compatible motion.
On failure keep the previous scene running and report the source path and line, accounting for any generated shader preamble.

**Draft shader inputs** follow [Synesthesia’s audio uniforms](https://synesthesia.live/docs/ssf/audio_uniforms.html).
Names, bindings and the exact TOML schema remain open.

| Input                            | Meaning                                                    |
| -------------------------------- | ---------------------------------------------------------- |
| `time`, `dt`                     | Elapsed time and step in seconds                           |
| `resolution`, scale, clip offset | Physical view size and mapping from buffer to view         |
| `bands`, `peaks`                 | Smoothed 0–1 levels and peak caps per channel, low to high |
| Hit strength                     | Short transient signal for the tip accent                  |
| `params`                         | Typed values for this view                                 |

Later, let shaders opt into `history` (recent band frames), `previous` (this view’s last image for trails) and richer `features`.
Candidates include band energies, fast/slow energy ratios, positive spectral flux for onsets, 400 ms momentary loudness in LUFS and stereo width from channel correlation and mid/side energy.
Allocate the extra textures and compute these features only for consumers that request them.

## Proof and comparison

1. **Measure GLava first**, before the main build, in a private, headless, GPU-accelerated Sway compositor on the reference machine.
   Include a no-visualizer control, account separately for the extra feed and deliberate delay, and exclude the lock-screen visualizer throughout.
2. **Prove the audio-to-pixel path in Sway** before testing on the real Hyprland desktop.
   Feed a real PipeWire sink tap through one FFT and a GLSL shader to draw a transparent bar.
   Verify a client underneath receives an actual click through the painted bar.
3. **Measure otorama’s three views** in the same isolated compositor on the same machine.
   Match appearance, resolution, refresh rate, wallpaper, audio route and stimulus, including repeated hits, music and silence.
   Report CPU, GPU engine use and memory for both programs across all three views.
   Verify zero steady idle redraws in otorama after motion settles.
   For both programs, measure median and tail delay from audio onset to visible response with a common timing reference and state the uncertainty.
   Submission time alone cannot show when a pixel changed.
   Separate intrinsic response from playback alignment.
4. **Before proposing a switch**, show lower resource cost and quicker intrinsic response in the numbers and better motion and timing in paired clips.
   Before cutover, verify sink changes, disconnect and recovery without microphone fallback, mixed refresh, clipping, scaling, silence and resume.
   Exercise live edits, including a broken shader, and the control socket.
   Check that hidden surfaces stay absent through hotplug and reload.

If feasible, compare transparency and motion with [vibe](https://github.com/TornaxO7/vibe) as an additional reference.
Its AGPLv3 code is for study only; do not copy it or substitute that comparison for the GLava measurements.

## Desktop switch and beta

**A benchmark does not authorize a desktop switch.**
Get explicit approval before testing on the real desktop, changing the desktop or dotfiles, pushing or publishing.
Retain the GLava presets and feed for rollback.

When one host replaces the three desktop instances, keep `hyprd`’s profile and sharing rules.
At startup and whenever the profile or sharing state changes, show views only if the resolved profile enables them and sharing is off.
Quickshell’s lock check rejects any layer at levels 1–3 on the focused output, including `bottom`.
On every lock, wait for `ctl hide` to unmap all otorama surfaces before that check.
Never start or remap desktop views while locked, regardless of power source.

Leave Quickshell’s separate `glava -e lock_rc.glsl --stdin` strip untouched during the desktop switch.
Full GLava retirement requires an album-tinted bar along the bottom of the focused output for the lifetime of the lock, without weakening the lock checks.
Consider the background layer only after proving its stacking order and frame delivery there.

Beta requires usage and calibration docs, example configs and shaders, and an Arch `PKGBUILD` that installs `UNLICENSE`.
AUR publication waits for beta readiness.
