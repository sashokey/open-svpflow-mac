# Guidelines

## Purpose

Open SVPflow adds motion-compensated frame interpolation to movie playback on Apple Silicon. Fork uses [upstream open-svpflow 0.1.4](https://github.com/Z1xus/open-svpflow/tree/badc0de73b274d73bb8dad4affece877261338ce) and adds macOS launcher for user's installed mpv. Simplify interpolation setup while preserving normal mpv playback, scaling, subtitles, scripts and user settings.

## What the fork adds

- Fix for packed motion vectors with negative vertical component. Both readers restore horizontal component affected by signed vertical value.
- Unaligned ARM64 loads for 4×4 SAD and SATD preserve exact motion-search costs for byte-aligned blocks. Remaining NEON implementation is upstream.
- ARM64 NEON for six-tap cubic downsampling in Super. Both passes preserve integer weights, rounding and edge handling. Other samples use scalar path.
- Precomputed cubic weights for 8-bit OpenCL shader 23 on Apple Silicon. Zero-origin 16-pixel field grid keeps texture reads and blend order with shared coordinates and weights.
- Shared GPU motion-field sampling for compatible 8-bit YUV420 chroma planes with shader 23. Paired U/V dispatch reuses pixel sampling and rounding helpers. Check packed source offsets, matching plane parameters and optional-effect compatibility.
- OpenCL frame transfer error handling waits for accepted transfers before returning frame buffers. If OpenCL can't confirm completion, abort host process to protect that memory.
- Python launcher and VapourSynth graph validate settings, prepare frames and interpolate at requested rate. mpv input normalizer can fit processing size to rendered video while preserving aspect ratio. Graph crops any preparation padding.
- SwiftUI launcher with file drop, playlist management, localized settings and compact playback-quality view. Independent mpv session keeps playing after launcher quits.
- GitHub Actions build tests engine and launcher, exercises extracted app with external mpv and checks published ARM64 ZIP. ZIP contains one ad-hoc signed app bundle with launcher and plugins.

## Decisions and ideas explored

- **Reuse the engine.** Early work considered separate interpolation engine. Upstream was already viable on Apple Silicon, so fork focused on verified vector fix and playback integration.
- **Keep playback dependencies external.** Considered bundling entire player stack for easier setup. Bundle launcher and plugins and check for Homebrew mpv, Python and VapourSynth. Users keep installed player and configuration.
- **Build the GUI on the existing launcher.** CLI established playback and settings behavior. SwiftUI exposes controls without hand-editing JSON and shares CLI settings contract.
- **Use the playback status to inform decisions.** Show recent playback quality and suggest lower target rate or lighter settings when suitable. Users choose settings. Interpolation changes apply from next file.

## Guidelines for future changes

- **Update these guidelines alongside every change.** Record affected behavior, scope and verification.
- **Keep the fork focused.** Reproduce issue before changing engine. Keep playback policy and compatibility in launcher or graph when issue originates there.
- **Keep settings consistent.** Derive controls and defaults from Python settings contract. Preserve settings-file semantics. Apply interpolation changes at next file boundary.
- **Explain compatibility precisely.** Refer to SVPflow parameter docs. Describe preset and supported settings by actual behavior. Identify options this implementation cannot reproduce.
- **Preserve the playback boundary.** Use local Unix-domain IPC for session control. Launcher makes no internet requests and has no telemetry or auto-updates. Start dependency installation at user's request. External mpv retains its capabilities.
- **Launch playback separately from the interface.** Packaged app starts background-only playback controller via Launch Services so controller and mpv can outlive `Quit App`. Controller stops when mpv closes. Verify reopen during playback shows same session and closing mpv clears it. Automate with hidden, silent player.
- **Size video before interpolation.** For viewport scaling, pause playback while mpv measures initial video area. Enable interpolation with fitted input graph in one filter update. Confirm startup after first interpolated frame. Run `tests/smoke_mpv.py` on extracted package to check startup and resize.
- **Verify the behavior users see.** Measure interpolation throughput separately from decoding and display. For window changes, check native app on isolated runner, including restored window sizes and long settings pane scrolling. Publish packages after automated build and extracted-app checks pass.

## Publishing releases

Use same numbered `vN` for GitHub tag and release title. Increment `N` each release, including prereleases. Set `version` in `.github/release.json` and use it in ZIP filename and localized app version label. Derive numeric macOS bundle fields from `N`. Publish via `.github/workflows/release.yml`. Verify tag points to tested commit and downloaded ZIP matches ARM64 CI package. Use `replacement` only with authorization to replace legacy ZIP and move its published tag. Pin existing tag commit and old asset name, then remove `replacement` for next release.

## Interpolation presets

`Smooth` uses uniform interpolation, quarter-pixel motion vectors, 8-bit synthesis and 16-pixel motion-vector grid step. Default native options produce 16×16 blocks with zero overlap. Imported native options may override generated engine parameters. Select target frame rate and performance settings separately from preset.

## Verifying engine changes

For performance-only changes, compare with known engine build using identical input frames, processing dimensions, output format, target rate, preset and backend. Check affected stage directly. Compare every byte of Y, U and V output planes, including synthesized frames. For motion-search optimizations, also compare vector payloads. Each result from one backend applies to that backend and its settings.

Measure kernel and calling stage. Include preparation and cache costs in stage measurement. Alternate repeated reference and candidate runs under identical conditions. Per run, record test-process CPU Time, GPU Time and elapsed time. Record other processes' CPU Time and GPU Time separately.

Test both builds at 120 and 240 FPS with reference profile. Report elapsed time and byte equality per fragment and rate.

Record measured speedup scope and separate exploratory results from adopted optimizations.

For playback regressions, use pinned build manifest. Run cumulative commits chronologically with fixed runtime settings across engine changes. Use reference 16-pixel motion-vector grid and same baseline for isolated changes. Measure decoder and video-output drops separately in same media interval at 120 and 240 FPS. Per run, save elapsed playback time and foreground/background CPU Time and GPU Time. Benchmark with hidden, silent mpv and `vo=null`.

Recheck interrupted comparisons by repeating selected runs with original settings and retaining retest data with original series. Reuse completed runs with matching binaries, launcher and runtime settings. Record reused runs.

Assess current-release optimization with both variants from same commit. Vary only tested optimization and use same frame reference.

For interpolation calculation changes, hold known intermediate source frames out of input. Compare each engine's reconstruction with same profile. Once chosen, freeze result as pixel reference for later performance-only changes.

See [README](README.md) for installation, usage and compatibility.
