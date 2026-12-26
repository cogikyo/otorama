# Blood notes

## Keep foreign memory alive

Blood 0.0.21 checks non-null pointer arguments before entering an `@c_fn`.
PipeWire can omit a properties dictionary, so `on_global`, `RegistryEvents.global` and `global` all use `Option<std.ffi.Ptr<Dict>>`.
A missing `default.audio.sink` value clears the saved default.

Keep listener state at stable addresses until the callback source is gone.
`Monitor.close` stops the stream before freeing the allocations.
The PipeWire callback only writes a preallocated ring and signals the host.
The host drains the ring from the poll loop.

An owned buffer can be freed after its last use, before the end of its scope.
Libpng keeps a pointer to the encoded bytes between `png_image_begin_read_from_memory` and `png_image_finish_read`.
`decode_png` borrows the caller's vector through both calls.

## Share analysis, keep separate clocks

`Analysis` keeps the 5 ms sound grid, waveform and history.
`Engine` supplies `uDetail` and `uHit` on demand from five 512-point octave windows.
Both FFT paths pack left and right into real and imaginary parts and recover the channels from bins `i` and `N - i` before computing power.

`Engine.push` carries the sample count modulo 48,000 across batches.
Rounding each 256-sample hop to 5,333,333 ns would lose a nanosecond every three hops.
Each `Player` owns its read cursors, so a fast display can't consume a slower display's hits.

## Reload without blocking hide

Watch the parent directory and filename so an atomic save still registers.
A worker prepares the candidate with a fresh `Watch` and a shared GL context.
While it runs, `drive` handles Wayland, control, audio and window events.
Wait for the worker's waker before joining: an immediate `Task.join_ok` can run the fork on the caller.

Layer destruction queues Wayland requests.
The sync callback confirms that the compositor processed them before the control server replies to `hide`.
