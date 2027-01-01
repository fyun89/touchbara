#!/usr/bin/env bash
# Builds Touchbara in release mode and packages it as build/Touchbara.app, with Sparkle.framework embedded. The version
# comes from version.env (TOUCHBARA_VERSION_FILE names another file, relative to the repository root).
# scripts/release_lib.sh holds the version, mode and plist functions.
# Local build (no release input set): signed with the local "Touchbara Dev" certificate when that certificate exists
# (permissions then survive a rebuild), ad hoc otherwise. The app carries no update key, so it has no update feed.
# Release build (TOUCHBARA_FEED_URL, TOUCHBARA_ED_PUBLIC_KEY and TOUCHBARA_SIGN_IDENTITY all set): the update keys are
# written, and every piece is signed with TOUCHBARA_SIGN_IDENTITY under the hardened runtime, with a timestamp. A partial
# set stops the build before anything is built.
# TOUCHBARA_APP_OUT sets another output folder: default build/, a relative path counts from the repository root.
# Only Touchbara.app inside that folder is replaced.
# The repository's LICENSE is copied into the bundle as Contents/Resources/LICENSE, which the licence sheet reads.
# assets/THIRD-PARTY-LICENSES.txt (Sparkle's licence and notices) is copied as Contents/Resources/THIRD-PARTY-LICENSES.txt.
# assets/AppIcon.icns and assets/MenuBarIcon.svg are copied as Contents/Resources/AppIcon.icns (the app icon) and
# Contents/Resources/MenuBarIcon.svg (the menu bar glyph). AppIcon.icns is made by scripts/make_icon.swift.
# The copy of the executable is stripped of its debug map (strip -S).
# Nothing in the app may name /Users/: check_no_user_paths (scripts/release_lib.sh) stops the build before anything is signed.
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

# The bundled Sparkle's licence and notices are copied the same way, so a build without them is refused too.
NOTICES_SRC="$ROOT/assets/THIRD-PARTY-LICENSES.txt"
if [ ! -f "$NOTICES_SRC" ]; then
    echo "THIRD-PARTY-LICENSES.txt not found at $NOTICES_SRC: the app bundle needs Sparkle's licence and notices" >&2
    exit 1
fi

# The version file and the build mode are read before the slow build, so a bad version or a partial release input
# stops the run at once.
# shellcheck source=scripts/release_lib.sh
. "$ROOT/scripts/release_lib.sh"
VERSION_FILE="${TOUCHBARA_VERSION_FILE:-$ROOT/version.env}"
read_version "$VERSION_FILE"
MODE="$(release_mode)"
echo "== $MODE build, version $APP_VERSION (build $APP_BUILD)"

echo "== swift build -c release --product Touchbara"
swift build -c release --product Touchbara

BIN_DIR="$(swift build -c release --show-bin-path)"
EXECUTABLE="$BIN_DIR/Touchbara"
if [ ! -x "$EXECUTABLE" ]; then
    echo "release executable not found: $EXECUTABLE" >&2
    exit 1
fi

# Sparkle.framework is in the build products when SwiftPM puts it there. Otherwise it comes from the binary artifact.
SPARKLE_SRC="$BIN_DIR/Sparkle.framework"
if [ ! -d "$SPARKLE_SRC" ]; then
    SPARKLE_SRC="$ROOT/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
fi
if [ ! -d "$SPARKLE_SRC" ]; then
    echo "Sparkle.framework not found in $BIN_DIR or in the package artifacts" >&2
    exit 1
fi

APP="$OUT/Touchbara.app"
echo "== bundle $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$EXECUTABLE" "$APP/Contents/MacOS/Touchbara"
# The copy loses its debug map, which names each object and module file in .build. The symbol table stays, so the
# functions keep their names. The build product in .build is not changed.
strip -S "$APP/Contents/MacOS/Touchbara"
# ditto keeps the framework's symlinks, which Sparkle depends on. The rpath lets the executable find the framework.
mkdir -p "$APP/Contents/Frameworks"
ditto "$SPARKLE_SRC" "$APP/Contents/Frameworks/Sparkle.framework"
install_name_tool -add_rpath @executable_path/../Frameworks "$APP/Contents/MacOS/Touchbara"
mkdir -p "$APP/Contents/Resources"
cp "$LICENSE_SRC" "$APP/Contents/Resources/LICENSE"
cp "$NOTICES_SRC" "$APP/Contents/Resources/THIRD-PARTY-LICENSES.txt"
cp "$APP_ICON_SRC" "$APP/Contents/Resources/AppIcon.icns"
cp "$MENU_ICON_SRC" "$APP/Contents/Resources/MenuBarIcon.svg"

# The version keys below are placeholders: stamp_plist writes the version and build after this heredoc.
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

stamp_plist "$APP/Contents/Info.plist" "$MODE"
# Nothing in the app may name a folder of the build Mac. This stops the build before anything is signed.
check_no_user_paths "$APP"

# Local builds sign with the development certificate when it exists, otherwise ad hoc. Release builds sign with the
# release identity, whose value is never printed. No -v: a self-signed certificate is not listed as valid. Capture
# first, then search, so grep cannot end the pipe early.
LOCAL_IDENTITY="-"
if [ "$MODE" = local ]; then
    IDENTITIES="$(security find-identity -p codesigning)"
    if grep -F -q "\"$CERT_NAME\"" <<< "$IDENTITIES"; then
        LOCAL_IDENTITY="$CERT_NAME"
        echo "== codesign with the $CERT_NAME certificate"
    else
        echo "== ad-hoc codesign"
        echo "note: no \"$CERT_NAME\" certificate found; macOS will reset the app's permissions on each rebuild (see README_DEV.md, After each rebuild)"
    fi
else
    echo "== release codesign with the hardened runtime and timestamps"
fi

# Signs one piece of the bundle with the flags its mode needs. Release: the release identity, the hardened runtime and
# a timestamp on every piece, as notarization needs for each nested binary. Local: no runtime flag. A second argument of
# keep-entitlements keeps the entitlements that Sparkle's build gave the piece. --force replaces Sparkle's signatures.
sign_piece() {
    local piece="$1" keep="${2:-}"
    local -a flags=(--force)
    if [ "$MODE" = release ]; then
        flags+=(--options runtime --timestamp --sign "$TOUCHBARA_SIGN_IDENTITY")
    else
        flags+=(--sign "$LOCAL_IDENTITY")
    fi
    if [ "$keep" = keep-entitlements ]; then
        flags+=(--preserve-metadata=entitlements)
    fi
    codesign "${flags[@]}" "$piece"
}

# Inside out, one piece at a time: the XPC services, Autoupdate and Updater.app, then the framework, then the app.
SPARKLE_VERSIONED="$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
sign_piece "$SPARKLE_VERSIONED/XPCServices/Installer.xpc"
sign_piece "$SPARKLE_VERSIONED/XPCServices/Downloader.xpc" keep-entitlements
sign_piece "$SPARKLE_VERSIONED/Autoupdate"
sign_piece "$SPARKLE_VERSIONED/Updater.app"
sign_piece "$APP/Contents/Frameworks/Sparkle.framework"
sign_piece "$APP"
# --deep is used here only to verify: every nested piece is checked.
codesign --verify --deep --strict --verbose=2 "$APP"

echo "built $APP"
