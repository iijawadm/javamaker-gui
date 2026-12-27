<div align="center">

<img src="assets/banner.png" alt="JavaMaker GUI" width="100%" />

<br />

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Release](https://img.shields.io/badge/Release-v2.0.0-4cc2ff.svg)](https://github.com/iijawadm/javamaker-gui/releases/tag/v2.0.0)
[![Linux AppImage](https://img.shields.io/badge/Linux-AppImage-f59e0b.svg)](https://github.com/iijawadm/javamaker-gui/releases/tag/v2.0.0)
[![Flutter 3](https://img.shields.io/badge/Built%20with-Flutter%203-02569b.svg)](pubspec.yaml)

**Turn Java `.jar` files into native Linux desktop launchers with one click — no terminal required.**

[Download `.AppImage`](https://github.com/iijawadm/javamaker-gui/releases/tag/v2.0.0) · [Features](#features) · [Build AppImage](#build-the-linux-appimage) · [License](#license)

</div>

---

## Features

- **Fluid Glass, Dark & Light themes** — Optical liquid-glass default built with Flutter 3, plus crisp Dark and Light toggles.
- **Custom icon & live preview** — Pick any PNG/JPG/WebP/SVG/ICO icon with an instant preview, or fall back to the built-in JavaMaker icon automatically.
- **Smart auto-naming & CLI support** — Selecting a `.jar` (or passing it as a CLI argument) automatically suggests a clean app name and displays file size.
- **Built-in Java runtime detection** — Live status badge shows your installed Java version and executable path.
- **Advanced launcher options** — Configure Freedesktop menu categories, optional JVM arguments (e.g. `-Xmx2G`), and `Terminal=true/false`.
- **Installed launcher manager** — Browse, launch, or cleanly remove every launcher created by JavaMaker (including its copied `.jar` and icon).
- **Portable Linux AppImage** — Single self-contained executable with `.desktop` integration, custom icon, and AppStream metadata.

---

## Download & Run (Linux AppImage)

Download `JavaMaker-2.0.0-x86_64.AppImage` from the [Releases page](https://github.com/iijawadm/javamaker-gui/releases/tag/v2.0.0), then:

```bash
chmod +x JavaMaker-2.0.0-x86_64.AppImage
./JavaMaker-2.0.0-x86_64.AppImage
```

You can also pre-load a `.jar` directly:

```bash
./JavaMaker-2.0.0-x86_64.AppImage /path/to/app.jar
```

*(Requires Java / OpenJDK installed on the host to run generated launchers.)*

---

## Build from Source

### Prerequisites
- Flutter SDK (stable, Dart `>=3.3.0`)
- Linux build toolchain (`clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev` / `gtk3-devel`)

```bash
git clone https://github.com/iijawadm/javamaker-gui.git
cd javamaker-gui
flutter pub get
flutter analyze
flutter test
flutter run -d linux
```

---

## Build the Linux AppImage

```bash
chmod +x packaging/appimage/build_appimage.sh
./packaging/appimage/build_appimage.sh
```

The script builds the release bundle, validates the `.desktop` entry and AppStream XML, and writes:
- `dist/JavaMaker-2.0.0-x86_64.AppImage`
- `dist/JavaMaker-2.0.0-x86_64.AppImage.sha256`

---

## Where Files Are Stored

- Desktop entries: `~/.local/share/applications/javamaker-<slug>.desktop`
- Copied JAR files: `~/.local/share/javamaker/jars/`
- Copied icons: `~/.local/share/javamaker/icons/`

---

## Author

**Jawad Maayah** — [@iijawadm](https://github.com/iijawadm)

## License

Licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE).
