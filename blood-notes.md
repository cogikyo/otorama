# Blood notes

## Host integration in Blood 0.0.21

### Declare nullable pointers where C enters

In Go, a `*T` argument can arrive as `nil`.
Blood’s `@c_fn` wrapper traps on a null `std.ffi.Ptr<T>` before the function body can call `.is_null()`.
That check still works on a pointer read from a C struct, such as `plane.chunk` in `Writer.append`.

PipeWire can omit the properties dictionary.
Use `Option<std.ffi.Ptr<Dict>>` in the `std.ffi.CFn` returned by `PipeWire.on_global()`, the `RegistryEvents.global` listener field and the `global` entry point.
Then `let .Some(dict) = props else { return }` skips events without properties.
In `property`, a missing `default.audio.sink` value means **clear the saved default**, so returning early would keep a stale sink.

### Watch a name across atomic saves

An editor can rename a new file over the old one, replacing the inode.
`Watch` monitors the parent directory and matches events by watch descriptor and filename.

The host registers `h.watch.fd()` with `std.sys.Poll` once.
`h.watch.load(path)` borrows the watch mutably to rebuild the directory watches on the same inotify fd.
`Watch` is linear: `otorama.config.Watch.close(move h.watch)` consumes it at shutdown.

### Pack both channels into one FFT per window

The host calls `h.engine.push(h.pcm, batch.end_ns)` after draining capture, outside the PipeWire callback.
Every 256 stereo frames (one hop) during active analysis, `Engine` reuses one `Transform` across five 512-point windows.
Each stage filters and halves the sample rate, so the next window covers twice as much audio for finer bass resolution.

`Transform.add` applies a scaled, squared Hann window and packs left into the real part and right into the imaginary part.
After `audio.fft_radix2_inplace(mut t.re, mut t.im, SIZE)`, combine bins `i` and `SIZE - i` **before** computing power or you lose the information needed to separate the channels.
`std.mem.swap(mut e.fft.levels, mut e.history[slot].db)` stores the finished levels and gives the next hop a reusable vector.

### Keep audio time across buffers and paints

At 48 kHz a hop lasts 5,333,333⅓ ns.
Rounding down at every hop would lose a nanosecond every three hops.
`Engine.push` keeps the frame count modulo 48,000 in `phase` and uses the same origin to convert the hop and buffer endpoints to nanoseconds.
It subtracts their difference from `batch.end_ns`.

`fill` tracks how much of a hop arrived in earlier buffers.
A partial hop can report a hit before the next FFT.

Each surface owns a `Motion` with a cursor into the engine’s shared, bounded history.
The host subtracts any delay beyond one display period from `now` to get the cutoff.
In `pane.motion.step(h.engine, cutoff, period, v.settings)`, Blood borrows the receiver mutably and the engine read-only.
A fast output can advance without consuming a slower output’s hits.

With silent buffers, the engine lets the windows drain, then skips FFTs while it checks incoming levels.
Even if buffers stop altogether, the bars can finish falling.
Since `Bar` has `@derive(Copy)`, `let bar = m.bars[i]` would advance only a copy.
Call `m.bars[i].advance(...)` directly so the next paint starts with the height and velocity from this one.

Once visible motion settles and no history is pending, a clean surface needs no redraw timer.
Peak caps only count toward that decision if the shader uses them.

## Earlier lab proofs

Two separate lab proofs used Blood 0.0.21 on Linux x86-64.
Neither was a shipped feature or a benchmark.

- **Graphics:** A private 4K Sway display on an AMD Radeon 8060S showed a 120×2160 strip.
  A synthetic level drove the translucent bars, with the background visible through the gaps.
- **Audio:** A private PipeWire sink supplied a 440 Hz tone and silence.
  The tone usually peaked at FFT bin 9, as expected: 440 Hz × 1,024 samples ÷ 48,000 Hz ≈ 9.39.
  Silence gave zero RMS and zero in every band.

### Calling C from Blood

The app declared narrow `extern service` interfaces for `Wl`, `Egl`, `Gl` and `PipeWire`.
In `package.blood`, `ffi.symbols` allowed C names such as `pw_*` and `otorama_process`, while `linux: Link` named the libraries to link.
The Hann window and in-place FFT came from a Blood dependency instead: `audio` with `source: .Blood`, locked to the Blood tag `v0.0.21`.

For a callback, the same symbol appears on both sides.
`@c_fn("otorama_process")` exported the Blood function `process` to C.
`@c_symbol("otorama_process")` let `PipeWire.callback()` fetch a typed `std.ffi.CFn` pointer for the event table without running `process`.

C enters `process` directly, so the callback supplied its own `provide { PipeWire, std.Unsafe }` block.
Helpers such as `Writer.append` declared those services in `needs` instead.

### Buffer checks and listener lifetimes

`PipeWire.dequeue` returned `Option<std.ffi.Ptr<Buffer>>`: `.None` meant there was no buffer to process.
Even with `.Some(buffer)`, the nested plane and chunk pointers needed separate `.is_null()` checks.
The callback requeued the buffer even when `Writer.append` rejected its contents.

The PipeWire event table and the writer state had to stay at stable addresses after `open` returned.
`Monitor` was a `linear struct`, so the caller had to consume it exactly once.
The caller scheduled cleanup with `defer otorama.audio.Monitor.close(move monitor)` immediately after opening the stream.
`close` stopped the thread loop and destroyed the stream before freeing the callback state.
During setup, `errdefer` released resources if `open` failed partway through.

### Layout and Wayland requests

`@repr(C)` gave plain data structs such as `Format` and `Message` their C layout.
PipeWire’s SPA format POD still needed explicit padding: `Property` included a `u32` after its value.

`wl_proxy_marshal_array_flags` took an argument array instead of C varargs.
The binding used `@ptr mut args: [u64]` for the argument slots on this target.
The registry, layer surface and frame callbacks shared one `Events` allocation, so the code destroyed their proxies before freeing it.

For click-through, pass a **non-null, empty `wl_region`** to `set_input_region`.
Null makes the whole surface accept input, even where the shader draws transparent pixels.

### Keep audio time independent of paint

The callback copied stereo frames into preallocated slots and published a window every 1,024 frames.
When a new window was ready, `monitor.latest()` took the newest one, ran the FFT on the reader thread and returned a `view Reading`.

To check allocations, compare `std.perf.heap_allocs()` immediately before and after `latest()`, before formatting the log line.
A zero difference covers only what Blood counted on that thread, not the callback or C libraries.

Of the three slots, one belonged to the writer, one to the reader and only one held an unread window.
In the tone log, consecutive polls jumped from frame 130,048 to 132,096, skipping the window ending at 131,072.
Polling once per paint can lose a short hit, and Wayland frame callbacks can stop while a surface is hidden.
Run analysis every fixed number of audio frames (the hop) and keep a history so each view can read the peaks since its last paint.
