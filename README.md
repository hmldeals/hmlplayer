# HML Player

A modern, lightweight video player for Windows, built with **Qt 6 (QML)** and **libmpv**.

![HML Player icon](resources/hml-256.png)

## Features

- Plays almost anything mpv/FFmpeg can: MKV, MP4, AVI, MOV, WebM, HEVC, AV1… with hardware decoding
- Subtitle and audio track menus, auto-loading of external subtitles (`movie.srt`, `movie.en.srt`),
  subtitle delay and size, drag & drop of subtitle files
- A-B repeat, playback speed, screenshots (saved to the Desktop)
- Video adjust (brightness, contrast, saturation, gamma, hue, rotate, mirror, deinterlace)
- 10-band audio equalizer with presets, audio delay
- Open URLs / streams (HTTP, HLS `.m3u8`, RTMP, RTSP)
- Frameless, always-on-top window with auto-hiding title and control bars;
  controls shrink to fit small windows
- Single window: opening another video plays it in the running player
- Remembers window size, position and maximized state
- Installer with file associations and its own file icons

## Keyboard shortcuts

| Key | Action |
|---|---|
| Space / click | Play / pause |
| ← / → | Seek 5 s |
| ↑ / ↓ / mouse wheel | Volume |
| F / Enter / double-click | Fullscreen |
| M | Mute |
| S / A | Next subtitle / audio track |
| , / . | Subtitle delay −/+ 0.1 s |
| L | A-B repeat |
| E | Video & audio adjust panel |
| Ctrl+E | Screenshot |
| Ctrl+O / Ctrl+U | Open file / URL |

## Building (Windows)

1. Install [MSYS2](https://www.msys2.org/), then in PowerShell:

   ```powershell
   C:\msys64\usr\bin\bash.exe -lc "pacman -S --needed --noconfirm mingw-w64-ucrt-x86_64-toolchain mingw-w64-ucrt-x86_64-cmake mingw-w64-ucrt-x86_64-ninja mingw-w64-ucrt-x86_64-qt6-base mingw-w64-ucrt-x86_64-qt6-declarative mingw-w64-ucrt-x86_64-qt6-tools mingw-w64-ucrt-x86_64-mpv mingw-w64-ucrt-x86_64-nsis"
   ```

2. Development build (uses MSYS2's shared Qt and libmpv) and run:

   ```powershell
   .\build.ps1
   .\run.ps1
   ```

3. Release build — the small (~18 MB) installer. HML ships a *lean* stack:
   a decoder-only FFmpeg, an OpenGL-only libplacebo, one self-contained
   `libmpv-2.dll`, and a static, ICU-free Qt linked into `HMLPlayer.exe`.
   Build those once (they go to `C:\msys64\opt\hml-deps`; Qt takes a while):

   ```powershell
   C:\msys64\usr\bin\bash.exe -lc "pacman -S --needed --noconfirm make diffutils mingw-w64-ucrt-x86_64-nasm mingw-w64-ucrt-x86_64-meson"
   ```

   Then from an MSYS2 UCRT64 shell (with `git` installed: `pacman -S git`) run, in order:

   ```sh
   tools/lean/fetch-sources.sh      # downloads + verifies FFmpeg, mpv, libplacebo, Qt
   tools/lean/build-ffmpeg.sh
   tools/lean/build-libplacebo.sh
   tools/lean/build-mpv.sh
   tools/lean/build-qt.sh
   ```

   After that, each release is one command (`dist\HMLPlayer-Setup-<version>.exe`):

   ```powershell
   .\release.ps1
   ```

`tools/make-icons.ps1` regenerates the icons in `resources/`.

## Project layout

| Path | What |
|---|---|
| `src/MpvObject.*` | QML item that renders libmpv through OpenGL and exposes playback state |
| `src/main.cpp` | App startup, single-instance handoff |
| `qml/Main.qml` | The whole UI |
| `tools/lean/` | Builds the lean FFmpeg/libplacebo/libmpv/Qt stack and the release app |
| `tools/deploy.sh` | Bundles a development build with MSYS2's DLLs (large, for testing) |
| `installer/hmlplayer.nsi` | NSIS installer with file associations |

## Code signing policy

Release installers are built from this repository's source code by
[GitHub Actions](.github/workflows/build.yml): every upstream source (FFmpeg, mpv,
libplacebo, Qt) is pinned and verified by checksum in
[`tools/lean/fetch-sources.sh`](tools/lean/fetch-sources.sh), and the build
scripts in [`tools/lean`](tools/lean) are part of the repository.

HML Player is applying for free code signing from
[SignPath Foundation](https://signpath.org). Until that is approved, installers
are **not signed**, and Windows SmartScreen may warn when you run them.

**Team roles**

- Committers and reviewers: [hmldeals](https://github.com/hmldeals)
- Approvers (sign releases): [hmldeals](https://github.com/hmldeals)

Changes from people outside this list are reviewed by a committer before they are merged.

## Privacy

This program will not transfer any information to other networked systems
unless specifically requested by the user or the person installing or operating it.
HML Player has no telemetry, ads or update pings; it only goes online when you
open a URL or stream yourself.

## License

HML Player is free software, released under the **GNU General Public License v3.0** — see [LICENSE](LICENSE).

It uses [mpv](https://mpv.io/) (GPL), [FFmpeg](https://ffmpeg.org/) and [Qt](https://www.qt.io/) (LGPL),
which are distributed with the installer under their own licenses.
