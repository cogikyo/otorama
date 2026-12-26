# Blood notes

Two separate lab proofs used Blood 0.0.21 on Linux x86-64.
Neither was a shipped feature or a benchmark.

- **Graphics:** A private 4K Sway display on an AMD Radeon 8060S showed a 120×2160 strip.
  A synthetic level drove the translucent bars, with the background visible through the gaps.
- **Audio:** A private PipeWire sink supplied a 440 Hz tone and silence.
  The tone usually peaked at FFT bin 9, as expected: 440 Hz × 1,024 samples ÷ 48,000 Hz ≈ 9.39.
  Silence gave zero RMS and zero in every band.

## Calling C from Blood

The app declared narrow `extern service` interfaces for `Wl`, `Egl`, `Gl` and `PipeWire`.
In `package.blood`, `ffi.symbols` allowed C names such as `pw_*` and `otorama_process`, while `linux: Link` named the libraries to link.
The Hann window and in-place FFT came from a Blood dependency instead: `audio` with `source: .Blood`, locked to the Blood tag `v0.0.21`.

For a callback, the same symbol appears on both sides.
`@c_fn("otorama_process")` exported the Blood function `process` to C.
`@c_symbol("otorama_process")` let `PipeWire.callback()` fetch a typed `std.ffi.CFn` pointer for the event table without running `process`.

C enters `process` directly, so the callback supplied its own `provide { PipeWire, std.Unsafe }` block.
Helpers such as `Writer.append` declared those services in `needs` instead.

## Buffer checks and listener lifetimes

`PipeWire.dequeue` returned `Option<std.ffi.Ptr<Buffer>>`: `.None` meant there was no buffer to process.
Even with `.Some(buffer)`, the nested plane and chunk pointers needed separate `.is_null()` checks.
The callback requeued the buffer even when `Writer.append` rejected its contents.

The PipeWire event table and the writer state had to stay at stable addresses after `open` returned.
`Monitor` was a `linear struct`, so the caller had to consume it exactly once.
The caller scheduled cleanup with `defer otorama.audio.Monitor.close(move monitor)` immediately after opening the stream.
`close` stopped the thread loop and destroyed the stream before freeing the callback state.
During setup, `errdefer` released resources if `open` failed partway through.

## Layout and Wayland requests

`@repr(C)` gave plain data structs such as `Format` and `Message` their C layout.
PipeWire’s SPA format POD still needed explicit padding: `Property` included a `u32` after its value.

`wl_proxy_marshal_array_flags` took an argument array instead of C varargs.
The binding used `@ptr mut args: [u64]` for the argument slots on this target.
The registry, layer surface and frame callbacks shared one `Events` allocation, so the code destroyed their proxies before freeing it.

For click-through, pass a **non-null, empty `wl_region`** to `set_input_region`.
Null makes the whole surface accept input, even where the shader draws transparent pixels.

## Keep audio time independent of paint

The callback copied stereo frames into preallocated slots and published a window every 1,024 frames.
When a new window was ready, `monitor.latest()` took the newest one, ran the FFT on the reader thread and returned a `view Reading`.

To check allocations, compare `std.perf.heap_allocs()` immediately before and after `latest()`, before formatting the log line.
A zero difference covers only what Blood counted on that thread, not the callback or C libraries.

Of the three slots, one belonged to the writer, one to the reader and only one held an unread window.
In the tone log, consecutive polls jumped from frame 130,048 to 132,096, skipping the window ending at 131,072.
Polling once per paint can lose a short hit, and Wayland frame callbacks can stop while a surface is hidden.
Run analysis every fixed number of audio frames (the hop) and keep a history so each view can read the peaks since its last paint.
