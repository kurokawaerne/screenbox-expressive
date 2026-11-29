# Screenbox Expressive

A faithful rebuild of [Screenbox](https://github.com/huynhsontung/Screenbox) —
the modern Windows media player — for **Arch Linux**, with **libmpv** as the
playback engine instead of VLC and **Material Design 3 Expressive** as the
design language.

Screenbox itself is UWP + LibVLCSharp (Windows/Xbox only), so this is a
rebuild, not a port: its feature set, behaviour and spirit, re-implemented
natively for Linux. Chromecast is the one feature dropped (no mpv path).

## Non-negotiable: your mpv config just works

The player initializes libmpv with **your real mpv configuration directory**
(`$MPV_HOME`, else `$XDG_CONFIG_HOME/mpv`, else `~/.config/mpv`). Drop in your
`mpv.conf`, `input.conf`, Lua scripts and shaders — they apply inside the app
exactly as they do in mpv. The mechanism is `config=yes` + `config-dir=<dir>`
set **before** `mpv_initialize()`; see
[docs/m1-libmpv-embedding.md](docs/m1-libmpv-embedding.md). The single forced
override is `vo=libmpv`, which the embedded render API requires.

## Stack

- **Qt 6 + QML + C++17** (Core, Gui, Qml, Quick, QuickControls2)
- **libmpv render API, OpenGL backend**, hosted in a
  `QQuickFramebufferObject` video surface (the Haruna pattern) — the video is
  a normal scene-graph item, so the MD3E overlays compose on top of it on X11
  and Wayland alike. System libmpv found via pkg-config; nothing is bundled.
- **Material Design 3 Expressive** UI hand-built as a QML widget kit
  (`qml/md3e/`): expressive full-round shapes, MD3 color roles (dark scheme
  default), springy switch/slider motion, Material Symbols icons in the
  default (Outlined) style — never Rounded. The icon font is bundled.
- **CMake** build; GitHub Actions CI is the compiler of record.

## Runtime requirements

Nothing is bundled — the release tarball expects these on the system:

- **Qt 6 runtime** (Core, Gui, Qml, Quick, QuickControls2 + the QML modules
  QtQuick, QtQuick.Controls, QtQuick.Layouts, QtQuick.Dialogs) — on Arch this
  comes with `qt6-base` + `qt6-declarative`
- **mpv** (provides `libmpv.so.2`) — on Arch: `sudo pacman -S mpv`

## Install (from the release tarball)

```bash
tar -xzf screenbox-expressive-0.1.0.tar.gz
cd screenbox-expressive-0.1.0
./install.sh        # optional: desktop entry + icon for your user
./screenbox-expressive [file …]
```

Tarball layout: `bin/screenbox-expressive` (binary), `screenbox-expressive`
(launcher script), `screenbox-expressive.desktop`, `icon.png`, `install.sh`,
`README.md`, `LICENSE`. QML is compiled into the binary.

## Build from source

```bash
# Arch: sudo pacman -S cmake ninja pkgconf qt6-base qt6-declarative mpv
# Debian/Ubuntu: apt install cmake ninja-build pkg-config qt6-base-dev qt6-declarative-dev libmpv-dev
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
./build/screenbox-expressive
```

## Features (Screenbox parity, minus Chromecast)

- libmpv playback honoring your own mpv config directory
- Full transport: play/pause, seek bar, volume, speed (0.5–2.0×),
  audio/subtitle track pickers, aspect override + panscan crop, fullscreen
- Picture-in-picture window (the same video surface, moved — one render
  context), save frame as PNG image
- Gestures on the video: tap toggles controls, double-tap sides seek ±10s,
  double-tap centre play/pause, horizontal drag seeks, vertical drag and
  mouse wheel adjust volume
- YouTube-style hotkeys (Space/K, J/L, arrows, M, F, P, S, 0) plus
  number-row **1–4** window sizing (½×, 1×, 1.5× video size, maximize)
- Media library: recursive scan of ~/Videos + ~/Music (or your own folders)
- Playlists (.m3u): create, add/remove, play from any entry; live queue panel
- Resume position for local files (app-side store)
- Open files, URLs and network streams (anything mpv can open)
- Settings: config-dir display, dark/light theme, resume toggle, hwdec mode

## Milestones

- **M1** — libmpv embedding (render API + GL in a QQuickFramebufferObject,
  config dir honored) + MD3E kit + player window
- **M2** — full transport: gestures, hotkeys 1–4, speed, track pickers, PiP,
  frame save
- **M3** — media library + playlists + queue + resume
- **M4** — open URL / network streams
- **M5** — v0.1.0 tarball release via CI

## License

GPL-3.0 — see [LICENSE](LICENSE). Screenbox upstream is GPL-3.0; this
rebuild stays GPL-3.0.
