# Guidelines

## Purpose

Open SVPflow adds motion-compensated frame interpolation to movie playback on Apple Silicon. Fork uses [upstream open-svpflow 0.1.4](https://github.com/Z1xus/open-svpflow/tree/badc0de73b274d73bb8dad4affece877261338ce). It adds macOS launcher for user's installed mpv. Simplify interpolation setup. Preserve normal mpv playback, scaling, subtitles, scripts, and user settings.

## Engine and launcher boundaries

- Preserve signed packed-vector decoding in both readers. Preserve exact search costs, weights, rounding, and edges in ARM64 paths. Keep scalar fallback for other samples.
- Preserve zero-origin 16-pixel field sampling in shader 23. Preserve shared coordinates and blend order. For paired 8-bit YUV420 chroma, verify packed offsets, plane compatibility, and optional effects. Drain accepted OpenCL transfers before releasing frame buffers. Abort host unless you have evidence of completion.
- Keep mpv, Python, and VapourSynth external. Keep SwiftUI controls on CLI settings contract. Preserve video aspect ratio. Crop padding used to prepare graph. Show recent playback quality. Suggest lower rate or lighter settings where appropriate. Leave settings changes to user.

## Guidelines for future changes

- **Update these guidelines alongside every change.** Record affected scope.
- **Keep the fork focused.** If issue arises in launcher or graph, keep playback policy and compatibility in that component.
- **Keep settings consistent.** Derive controls and defaults from Python settings contract. Preserve settings-file semantics. Apply interpolation changes at next file boundary.
- **Explain compatibility precisely.** Refer to SVPflow parameter documentation. Describe preset and supported settings by actual behavior. Identify options this implementation cannot reproduce.
- **Preserve the playback boundary.** Use local Unix-domain IPC for session control. Launcher has no internet requests, telemetry, or auto-updates. Install dependencies on user request. External mpv retains its capabilities.
- **Launch playback separately from the interface.** Packaged app launches background-only playback controller via Launch Services. Controller and mpv can outlive `Quit App`. Controller stops when mpv closes. Verify reopen during playback shows same session. Verify closing mpv clears it. Automate with hidden, silent player.
- **Size video before interpolation.** For viewport scaling, pause playback while mpv measures initial video area. Enable interpolation with fitted input graph in one filter update. Verify startup after first interpolated frame. Run `tests/smoke_mpv.py` on extracted package to verify startup and resize.
- **Verify the behavior users see.** Measure interpolation throughput separately from decoding and screen output. For window changes, verify native app on isolated runner. Include restored window sizes and scrolling in long settings pane. Require verification of extracted app before publication.

## Publishing releases

Publish ARM64 ZIP with `.github/workflows/release.yml`. Use `replacement` only with authorization to replace legacy ZIP and move its published tag. Pin current tag commit and old asset name. Remove `replacement` for next release.

## Interpolation presets

`Smooth` uses uniform interpolation, quarter-pixel motion vectors, 8-bit synthesis, and 16-pixel motion-vector grid step. Default native options produce 16×16 blocks with zero overlap. Imported native options may override generated engine parameters. Select target frame rate and performance settings separately from preset.

## Verifying engine changes

For performance-only changes, compare with known engine build. Match input frames, processing dimensions, output format, target rate, preset, and backend. Verify affected stage directly. Compare every byte of Y, U, and V output planes, including synthesized frames. For motion-search optimizations, also compare vector payloads. Each result applies only to tested backend and settings.

Measure kernel and calling stage. Include preparation and cache costs in stage measurement. Alternate repeated reference and candidate runs under identical conditions. Per run, record test-process CPU Time, GPU Time, and elapsed time. Record CPU Time and GPU Time for other processes separately.

Test both builds at 120 and 240 FPS with reference profile. Report elapsed time and byte equality for each fragment and rate.

Record scope of measured speedup. Separate exploratory results from adopted optimizations.

For playback regressions, use pinned build manifest. Run cumulative commits chronologically with fixed runtime settings across engine changes. Use reference 16-pixel motion-vector grid and same baseline for isolated changes. Measure decoder and video-output drops separately in same media interval at 120 and 240 FPS. Per run, save elapsed playback time and foreground and background CPU Time and GPU Time. Benchmark with hidden, silent mpv and `vo=null`.

For interrupted comparisons, repeat selected runs with original settings. Keep retest data with original series. Reuse completed runs with matching binaries, launcher, and runtime settings. Record reused runs.

Assess current-release optimization with both variants from same commit. Vary only tested optimization. Use same frame reference.

For interpolation calculation changes, omit known intermediate source frames from input. Compare each engine's reconstruction with same profile. Freeze chosen result as pixel reference for later performance-only changes.

See [README](README.md) for installation, usage, and compatibility.
