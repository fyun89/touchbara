#!/usr/bin/env bash
# Makes the stored window layout of the disk image: the icon positions, the view settings and the picture reference that
# Finder keeps in .DS_Store. The owner runs it once, after scripts/dmg/background.swift has written
# assets/dmg/background.tiff, and then commits assets/dmg/DS_Store. Every release copies that file into its disk image.
# It drives Finder through AppleScript on this Mac, so it needs a logged-in desktop, and macOS asks once for permission
# for the terminal to control Finder. It writes the layout only when the layout stores the install window and names no
# home path and no user name.
# Usage: scripts/dmg/make_layout.sh APP_BUNDLE
#   APP_BUNDLE   the app to show in the window, such as a local build of Touchbara.app. A copy goes into a throwaway
#                image, which is deleted at the end.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd -P)"

# shellcheck source=scripts/release_lib.sh
. "$ROOT/scripts/release_lib.sh"

# The volume name is part of the layout: the picture reference and the stored positions name the volume's files, so the
# name comes from release_lib.sh, the same place the release takes it from.
VOLUME_NAME="$DMG_VOLUME_NAME"
MOUNT="/Volumes/$VOLUME_NAME"
PICTURE="$ROOT/assets/dmg/background.tiff"
LAYOUT="$ROOT/assets/dmg/DS_Store"
ATTACHED=0
WORK=""

# Stops the run and names the reason on stderr.
die() {   # MESSAGE...
    echo "make_layout: $*" >&2
    exit 1
}

# Ejects the template when it is still mounted, and removes the work folder, however the run ends.
cleanup() {
    if [ "$ATTACHED" -eq 1 ]; then
        hdiutil detach "$MOUNT" > /dev/null 2>&1 \
            || echo "make_layout: could not eject $MOUNT: eject it by hand" >&2
    fi
    if [ -n "$WORK" ]; then
        rm -rf "$WORK"
    fi
}
trap cleanup EXIT

if [ "$#" -ne 1 ]; then
    die "usage: scripts/dmg/make_layout.sh APP_BUNDLE"
fi
if [ ! -d "$1" ] || [ "${1%.app}" = "$1" ]; then
    die "not an app bundle: $1"
fi
APP="$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")"
if [ ! -f "$PICTURE" ]; then
    die "picture not found: $PICTURE (make it first: swift scripts/dmg/background.swift assets/dmg)"
fi
if [ -e "$MOUNT" ]; then
    die "$MOUNT already exists: eject the Touchbara disk first, then run again"
fi

WORK="$(mktemp -d)"
TEMPLATE="$WORK/template.dmg"

echo "== template image: read-write, $DMG_FILESYSTEM, volume $VOLUME_NAME"
hdiutil create -fs "$DMG_FILESYSTEM" -volname "$VOLUME_NAME" -type UDIF -size 50m -ov "$TEMPLATE" > /dev/null \
    || die "hdiutil could not make the template image"
hdiutil attach -readwrite -noverify -noautoopen "$TEMPLATE" > /dev/null \
    || die "hdiutil could not attach the template image"
ATTACHED=1
if [ ! -d "$MOUNT" ]; then
    die "the template did not mount at $MOUNT"
fi

echo "== picture, app and Applications link on the template"
mkdir "$MOUNT/.background" || die "could not make $MOUNT/.background"
cp "$PICTURE" "$MOUNT/.background/background.tiff" || die "could not copy the picture onto the template"
ditto "$APP" "$MOUNT/$VOLUME_NAME.app" || die "could not copy the app onto the template"
ln -s /Applications "$MOUNT/Applications" || die "could not add the Applications link"

# The window: icon view, no toolbar, status bar, path bar or sidebar, 128 point icons with 13 point labels under them,
# the picture behind the icons, and the two icon centers at 140 and 400 points across and 165 points down from the top
# of the window content. The bounds are the window frame that Finder reports, so the content area is checked by eye on
# the second Mac. Finder does not reliably keep a size that a script sets, so the script closes and reopens the window,
# makes it 10 points smaller, sets it back, and only then closes it for the last time.
cat > "$WORK/layout.applescript" <<'APPLESCRIPT'
on run argv
    set diskName to item 1 of argv
    tell application "Finder"
        tell disk diskName
            open
            set current view of container window to icon view
            set toolbar visible of container window to false
            set statusbar visible of container window to false
            set pathbar visible of container window to false
            set sidebar width of container window to 0
            set bounds of container window to {200, 120, 740, 480}
            set viewOptions to icon view options of container window
            set arrangement of viewOptions to not arranged
            set icon size of viewOptions to 128
            set text size of viewOptions to 13
            set label position of viewOptions to bottom
            set shows item info of viewOptions to false
            set shows icon preview of viewOptions to true
            set background picture of viewOptions to file ".background:background.tiff"
            set position of item "Touchbara.app" of container window to {140, 165}
            set position of item "Applications" of container window to {400, 165}
            update without registering applications
            delay 3
            close
            open
            delay 1
            set bounds of container window to {200, 120, 730, 470}
            delay 1
            set bounds of container window to {200, 120, 740, 480}
            close
        end tell
    end tell
end run
APPLESCRIPT

echo "== Finder lays out the window (it opens, resizes and closes once)"
osascript "$WORK/layout.applescript" "$VOLUME_NAME" \
    || die "Finder could not lay out the window: allow the terminal to control Finder, then run again"
sync
# Finder writes .DS_Store on its own schedule, so the template is ejected first, which makes Finder let go of it. It is
# then attached again, read-only and hidden from Finder, and the file is copied from that second mount.
echo "== eject the template and attach it again to read the layout"
hdiutil detach "$MOUNT" > /dev/null || die "could not eject $MOUNT: close any Finder window on it, then run again"
ATTACHED=0
hdiutil attach -readonly -nobrowse -noverify -noautoopen "$TEMPLATE" > /dev/null \
    || die "hdiutil could not attach the template image to read the layout"
ATTACHED=1
if [ ! -d "$MOUNT" ]; then
    die "the template did not mount at $MOUNT"
fi
if [ ! -f "$MOUNT/.DS_Store" ]; then
    die "Finder wrote no .DS_Store on the template"
fi
cp "$MOUNT/.DS_Store" "$WORK/DS_Store" || die "could not copy the layout off the template"

echo "== check the layout stores the install window"
check_layout_window "$WORK/DS_Store" || die "nothing was written to $LAYOUT: run make_layout.sh again"

echo "== check the layout names no home path and no user name"
USER_NAME="$(id -un)"
# .DS_Store keeps most names as UTF-16 big endian, with a zero byte before each ASCII character. Deleting the zero bytes
# turns those names into plain text, and one-byte names stay as they are. grep then counts the matches.
LC_ALL=C tr -d '\000' < "$WORK/DS_Store" > "$WORK/DS_Store.text" || die "could not read the layout for the check"
MATCHES="$(LC_ALL=C grep -a -c -F -e "$HOME" -e "/Users/" -e "$USER_NAME" "$WORK/DS_Store.text" || true)"
if [ "$MATCHES" != "0" ]; then
    die "the layout names a home path or a user name, or the check could not run; nothing was written to $LAYOUT"
fi

mkdir -p "$ROOT/assets/dmg"
cp "$WORK/DS_Store" "$LAYOUT" || die "could not write $LAYOUT"

echo "== eject the template and delete it"
hdiutil detach "$MOUNT" > /dev/null || die "could not eject $MOUNT: close any Finder window on it, then run again"
ATTACHED=0
rm -f "$TEMPLATE"

echo "wrote $LAYOUT"
echo "Empty the Trash now. The template image is deleted, and an old trashed copy could make Finder find the picture"
echo "in the wrong place. Then build a disk image and check it on a second Mac, in Light and in Dark appearance."
