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

2. Build and run:

   ```powershell
   .\build.ps1
   .\run.ps1
   ```

3. Build the installer (`dist\HMLPlayer-Setup-<version>.exe`), needs Git for Windows for `tools/deploy.sh`:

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
| `tools/deploy.sh` | Collects the exe and all DLLs/plugins into `dist/HMLPlayer` |
| `installer/hmlplayer.nsi` | NSIS installer with file associations |

## License

HML Player is free software, released under the **GNU General Public License v3.0** — see [LICENSE](LICENSE).

It uses [mpv](https://mpv.io/) (GPL), [FFmpeg](https://ffmpeg.org/) and [Qt](https://www.qt.io/) (LGPL),
which are distributed with the installer under their own licenses.
