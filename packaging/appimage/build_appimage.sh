#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

if [[ -n "${FLUTTER:-}" ]]; then
  FLUTTER_BIN="$FLUTTER"
elif [[ -x "$HOME/flutter/bin/flutter" ]]; then
  FLUTTER_BIN="$HOME/flutter/bin/flutter"
elif command -v flutter &>/dev/null; then
  FLUTTER_BIN="$(command -v flutter)"
else
  echo "flutter not found. Set FLUTTER=/path/to/flutter." >&2
  exit 1
fi

APPIMAGETOOL="${APPIMAGETOOL:-/tmp/appimagetool}"
if [[ ! -x "$APPIMAGETOOL" ]]; then
  echo "==> Downloading official appimagetool..."
  curl -fsSL "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage" -o "$APPIMAGETOOL"
  chmod +x "$APPIMAGETOOL"
fi

VERSION="$(grep '^version:' pubspec.yaml | head -1 | awk '{print $2}' | tr -d "'" | cut -d+ -f1)"
export ARCH="${ARCH:-x86_64}"

echo "==> Building release bundle with $FLUTTER_BIN"
"$FLUTTER_BIN" build linux --release

BUNDLE="$ROOT/build/linux/x64/release/bundle"
APPDIR="$ROOT/build/appimage/AppDir"
DIST="$ROOT/dist"
ICON="$SCRIPT_DIR/javamaker.png"
OUT="$DIST/JavaMaker-${VERSION}-${ARCH}.AppImage"

rm -rf "$APPDIR"
mkdir -p \
  "$DIST" \
  "$APPDIR/usr/share/applications" \
  "$APPDIR/usr/share/metainfo" \
  "$APPDIR/usr/share/icons/hicolor/256x256/apps"

cp -a "$BUNDLE"/* "$APPDIR/"
chmod +x "$APPDIR/javamaker"

cp -f "$ICON" "$APPDIR/com.javamaker.app.png"
cp -f "$ICON" "$APPDIR/usr/share/icons/hicolor/256x256/apps/com.javamaker.app.png"
ln -sf "com.javamaker.app.png" "$APPDIR/.DirIcon"

cp -f "$SCRIPT_DIR/com.javamaker.app.desktop" "$APPDIR/com.javamaker.app.desktop"
cp -f "$SCRIPT_DIR/com.javamaker.app.desktop" "$APPDIR/usr/share/applications/com.javamaker.app.desktop"
cp -f "$SCRIPT_DIR/com.javamaker.app.metainfo.xml" "$APPDIR/usr/share/metainfo/com.javamaker.app.metainfo.xml"

cat > "$APPDIR/AppRun" <<'EOF'
#!/usr/bin/env bash
HERE="$(dirname "$(readlink -f "${0}")")"
export LD_LIBRARY_PATH="$HERE/lib:${LD_LIBRARY_PATH:-}"
cd "$HERE" || exit 1
exec "$HERE/javamaker" "$@"
EOF
chmod +x "$APPDIR/AppRun"

if command -v desktop-file-validate &>/dev/null; then
  desktop-file-validate "$APPDIR/com.javamaker.app.desktop"
fi
if command -v appstreamcli &>/dev/null; then
  appstreamcli validate --no-net "$APPDIR/usr/share/metainfo/com.javamaker.app.metainfo.xml"
fi

echo "==> Packaging $OUT"
rm -f "$OUT" "$OUT.sha256"
ARCH="$ARCH" "$APPIMAGETOOL" --appimage-extract-and-run --no-appstream "$APPDIR" "$OUT"
chmod +x "$OUT"
(cd "$DIST" && sha256sum "$(basename "$OUT")" > "$(basename "$OUT").sha256")
ls -lh "$OUT" "$OUT.sha256"
