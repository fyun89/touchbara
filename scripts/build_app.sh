#!/usr/bin/env bash
# Builds Touchbara in release mode and packages it as build/Touchbara.app, signed with the local "Touchbara Dev"
# certificate when that certificate exists (permissions then survive a rebuild), ad hoc otherwise.
# TOUCHBARA_APP_OUT sets another output folder: default build/, a relative path counts from the repository root.
# Only Touchbara.app inside that folder is replaced.
# The repository's LICENSE is copied into the bundle as Contents/Resources/LICENSE, which the licence sheet reads.
# assets/AppIcon.icns and assets/MenuBarIcon.svg are copied as Contents/Resources/AppIcon.icns (the app icon) and
# Contents/Resources/MenuBarIcon.svg (the menu bar glyph). AppIcon.icns is made by scripts/make_icon.swift.
# Nothing is installed, and the app is not launched.
set -euo pipefail

# The one place the certificate name is written. The header comment keeps it as prose.
CERT_NAME="Touchbara Dev"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# The bundle is $OUT/Touchbara.app, the only path this script removes. An empty value or / is refused.
OUT="${TOUCHBARA_APP_OUT-$ROOT/build}"
if [ -z "$OUT" ]; then
    echo "TOUCHBARA_APP_OUT is set but empty: name a folder, or unset it to use build/" >&2
    exit 1
fi
case "$OUT" in
    /*) ;;
    *) OUT="$ROOT/$OUT" ;;
esac
mkdir -p "$OUT"
# A path made only of slashes is the root folder. pwd -P can print it with more than one slash (for example //).
RESOLVED_OUT="$(cd "$OUT" && pwd -P)"
case "$RESOLVED_OUT" in
    *[!/]*) ;;
    *) echo "TOUCHBARA_APP_OUT resolves to /: refusing to build there" >&2; exit 1 ;;
esac

# The licence sheet reads this copy from the bundle, so a build without the file is refused before it starts.
LICENSE_SRC="$ROOT/LICENSE"
if [ ! -f "$LICENSE_SRC" ]; then
    echo "LICENSE not found at $LICENSE_SRC: the app bundle needs it for View Licence" >&2
    exit 1
fi

# The app icon and the menu bar glyph are copied into the bundle the same way, so a build without either is refused too.
APP_ICON_SRC="$ROOT/assets/AppIcon.icns"
if [ ! -f "$APP_ICON_SRC" ]; then
    echo "AppIcon.icns not found at $APP_ICON_SRC: the app bundle needs it for the app icon (scripts/make_icon.swift makes it)" >&2
    exit 1
fi
MENU_ICON_SRC="$ROOT/assets/MenuBarIcon.svg"
if [ ! -f "$MENU_ICON_SRC" ]; then
    echo "MenuBarIcon.svg not found at $MENU_ICON_SRC: the app bundle needs it for the menu bar icon" >&2
    exit 1
fi

echo "== swift build -c release --product Touchbara"
swift build -c release --product Touchbara

BIN_DIR="$(swift build -c release --show-bin-path)"
EXECUTABLE="$BIN_DIR/Touchbara"
if [ ! -x "$EXECUTABLE" ]; then
    echo "release executable not found: $EXECUTABLE" >&2
    exit 1
fi

APP="$OUT/Touchbara.app"
echo "== bundle $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$EXECUTABLE" "$APP/Contents/MacOS/Touchbara"
mkdir -p "$APP/Contents/Resources"
cp "$LICENSE_SRC" "$APP/Contents/Resources/LICENSE"
cp "$APP_ICON_SRC" "$APP/Contents/Resources/AppIcon.icns"
cp "$MENU_ICON_SRC" "$APP/Contents/Resources/MenuBarIcon.svg"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Touchbara</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>dev.touchbara.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Touchbara</string>
    <key>CFBundleDisplayName</key>
    <string>Touchbara</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>27.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

# No -v: a self-signed certificate is not listed as valid. Capture first, then search, so grep cannot end the pipe early.
IDENTITIES="$(security find-identity -p codesigning)"
if grep -F -q "\"$CERT_NAME\"" <<< "$IDENTITIES"; then
    echo "== codesign with the $CERT_NAME certificate"
    codesign --force --sign "$CERT_NAME" "$APP"
else
    echo "== ad-hoc codesign"
    echo "note: no \"$CERT_NAME\" certificate found; macOS will reset the app's permissions on each rebuild (see README_DEV.md, After each rebuild)"
    codesign --force --sign - "$APP"
fi
codesign --verify --verbose=2 "$APP"

echo "built $APP"
