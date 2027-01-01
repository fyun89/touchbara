#!/usr/bin/env bash
# Builds the release artifacts of Touchbara: a Developer ID signed, notarized and stapled disk image, and the appcast that
# points at it. Both are written to build/release/. Nothing is uploaded or published. The script runs only in the public
# clone: the tree must be clean, the origin must be the public repository, and HEAD must equal origin/main.
# Usage: scripts/release.sh [--first-release] [--rehearsal VERSION_FILE]
#   --first-release    skips the previous-version check. Use it only for the first release. It is refused once a
#                      v* tag exists.
#   --rehearsal FILE   builds the version in FILE, a throwaway that must sit outside the work tree. It skips the
#                      previous-version check and the change log, and its release notes say it is a rehearsal.
# The disk image shows the install window from the picture and the stored layout in assets/dmg. Both files are
# committed, and the scripts in scripts/dmg make them. The run stops when either file is missing.
# Needs in the Keychain: a Developer ID Application identity (or TOUCHBARA_SIGN_IDENTITY set to its name or hash), the
# Sparkle update key made by generate_keys, and a notarytool profile named touchbara-notary. No credential is read from a
# file or passed on a command line.
set -euo pipefail

# Resolved before anything else changes directory, so a relative --rehearsal path counts from the caller's folder.
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"

# shellcheck source=scripts/release_lib.sh
. "$ROOT/scripts/release_lib.sh"

# Fixed by the release design: the one feed address the app reads, the download prefix of the release assets, the
# keychain profile of the notary service, and the notes line that marks a rehearsal build.
FEED_URL="https://github.com/fyun89/touchbara/releases/latest/download/appcast.xml"
DOWNLOAD_PREFIX="https://github.com/fyun89/touchbara/releases/download/v"
NOTARY_PROFILE="touchbara-notary"
REHEARSAL_NOTES="Rehearsal build, not a release."

SPARKLE_BIN="$ROOT/.build/artifacts/sparkle/Sparkle/bin"
GENERATE_KEYS="$SPARKLE_BIN/generate_keys"
GENERATE_APPCAST="$SPARKLE_BIN/generate_appcast"
RELEASE_DIR="$ROOT/build/release"
WORK="$RELEASE_DIR/work"

# Stops the release and names the reason on stderr.
die() {   # MESSAGE...
    echo "release: $*" >&2
    exit 1
}

# Stops for a command line the script does not accept. Status 2 marks a usage error, not a failed release.
usage_error() {   # MESSAGE...
    echo "release: $*" >&2
    echo "usage: scripts/release.sh [--first-release] [--rehearsal VERSION_FILE]" >&2
    exit 2
}

# Sends ARCHIVE to the notary service and waits for the result. Passes only when the result is Accepted. Otherwise it
# prints the notary log of the submission, when there is one, and stops.
notarize() {   # ARCHIVE LABEL
    local archive="$1" label="$2" json submit_status=0 status id
    json="$WORK/notary-$label.json"
    echo "== notarize the $label"
    xcrun notarytool submit "$archive" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json \
        > "$json" || submit_status=$?
    status="$(notary_field "$json" status 2> /dev/null)" || status=""
    id="$(notary_field "$json" id 2> /dev/null)" || id=""
    if [ "$submit_status" -eq 0 ] && [ "$status" = "Accepted" ]; then
        return 0
    fi
    if [ -n "$id" ]; then
        xcrun notarytool log "$id" --keychain-profile "$NOTARY_PROFILE" || true
    fi
    die "notarization of the $label was not accepted (status: ${status:-none}, notarytool exit $submit_status)"
}

FIRST_RELEASE=0
REHEARSAL_MODE=0
REHEARSAL=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        --first-release)
            FIRST_RELEASE=1
            shift
            ;;
        --rehearsal)
            if [ "$#" -lt 2 ] || [ -z "$2" ]; then
                usage_error "--rehearsal needs a version file"
            fi
            REHEARSAL_MODE=1
            REHEARSAL="$2"
            shift 2
            ;;
        -h | --help)
            echo "usage: scripts/release.sh [--first-release] [--rehearsal VERSION_FILE]"
            exit 0
            ;;
        *)
            usage_error "unknown argument: $1"
            ;;
    esac
done
if [ "$FIRST_RELEASE" -eq 1 ] && [ "$REHEARSAL_MODE" -eq 1 ]; then
    usage_error "--first-release and --rehearsal cannot be combined"
fi

REHEARSAL_FILE=""
if [ "$REHEARSAL_MODE" -eq 1 ]; then
    if [ ! -f "$REHEARSAL" ]; then
        die "rehearsal version file not found: $REHEARSAL"
    fi
    REHEARSAL_DIR="$(cd "$(dirname "$REHEARSAL")" && pwd -P)" || die "cannot open the folder of $REHEARSAL"
    case "$REHEARSAL_DIR/" in
        "$ROOT/"*)
            die "the rehearsal version file must sit outside the work tree: $REHEARSAL"
            ;;
    esac
    REHEARSAL_FILE="$REHEARSAL_DIR/$(basename "$REHEARSAL")"
fi

cd "$ROOT"

echo "== checks: clean tree, public origin, HEAD equal to origin/main"
DIRTY="$(git status --porcelain)" || die "git status failed"
if [ -n "$DIRTY" ]; then
    echo "$DIRTY" >&2
    die "the working tree is not clean: commit or remove the files listed above, then run the release again"
fi
ORIGIN_URL="$(git remote get-url origin)" || die "the repository has no origin remote"
if ! origin_is_public "$ORIGIN_URL"; then
    die "origin is not the public repository: run the release only in the public clone"
fi
git fetch --tags origin || die "git fetch --tags origin failed"
HEAD_SHA="$(git rev-parse HEAD)" || die "cannot read HEAD"
MAIN_SHA="$(git rev-parse --verify --quiet refs/remotes/origin/main)" || die "origin/main is missing after the fetch"
if [ "$HEAD_SHA" != "$MAIN_SHA" ]; then
    die "HEAD is not origin/main: check out the published main, then run the release again"
fi

# A release starts from an empty output folder, so no earlier disk image or appcast can be shipped by mistake.
rm -rf "$RELEASE_DIR"
mkdir -p "$WORK"
trap 'rm -rf "$WORK"' EXIT

echo "== versions and change log"
if [ "$REHEARSAL_MODE" -eq 1 ]; then
    VERSION_FILE="$REHEARSAL_FILE"
else
    VERSION_FILE="$ROOT/version.env"
    if [ "$FIRST_RELEASE" -eq 1 ]; then
        check_first_release "$ROOT" || exit 1
    else
        PREVIOUS_TAG="$(previous_tag "$ROOT")" || die "cannot list the release tags"
        if [ -z "$PREVIOUS_TAG" ]; then
            die "no v* release tag exists: the first release needs --first-release"
        fi
        if ! git show "$PREVIOUS_TAG:version.env" > "$WORK/previous.env" 2> /dev/null; then
            die "tag $PREVIOUS_TAG holds no version.env, so the previous version is unknown"
        fi
        read_version "$WORK/previous.env" || die "version.env at $PREVIOUS_TAG is not valid"
        PREVIOUS_PAIR="$APP_VERSION/$APP_BUILD"
    fi
fi
read_version "$VERSION_FILE" || die "$VERSION_FILE is not valid"
APP_PAIR="$APP_VERSION/$APP_BUILD"
if [ "$REHEARSAL_MODE" -eq 1 ]; then
    printf '%s\n' "$REHEARSAL_NOTES" > "$WORK/notes.md"
else
    if [ "$FIRST_RELEASE" -eq 0 ]; then
        check_version_rose "$PREVIOUS_PAIR" "$APP_PAIR" || exit 1
    fi
    check_changelog "$APP_VERSION" "$APP_BUILD" "$ROOT/CHANGELOG.md" || exit 1
    release_notes "$APP_VERSION" "$APP_BUILD" "$ROOT/CHANGELOG.md" > "$WORK/notes.md" || exit 1
fi

echo "== signing identity and Sparkle update key"
if [ -n "${TOUCHBARA_SIGN_IDENTITY+x}" ]; then
    if [ -z "$TOUCHBARA_SIGN_IDENTITY" ]; then
        die "TOUCHBARA_SIGN_IDENTITY is set but empty"
    fi
    IDENTITY="$TOUCHBARA_SIGN_IDENTITY"
else
    security find-identity -v > "$WORK/identities.txt" || die "security find-identity failed"
    IDENTITY="$(developer_id_from_listing "$WORK/identities.txt")" || exit 1
fi
echo "identity: selected (the name is not printed)"
if [ ! -x "$GENERATE_KEYS" ]; then
    die "generate_keys not found at $GENERATE_KEYS: run swift build -c release first"
fi
if [ ! -x "$GENERATE_APPCAST" ]; then
    die "generate_appcast not found at $GENERATE_APPCAST: run swift build -c release first"
fi
"$GENERATE_KEYS" -p > "$WORK/keys.txt" 2>&1 \
    || die "generate_keys -p failed: the Sparkle update key is not in the Keychain"
PUBLIC_KEY="$(public_key_from_output "$WORK/keys.txt")" || exit 1

echo "== build the release app into $RELEASE_DIR (version $APP_VERSION, build $APP_BUILD)"
TOUCHBARA_FEED_URL="$FEED_URL" \
TOUCHBARA_ED_PUBLIC_KEY="$PUBLIC_KEY" \
TOUCHBARA_SIGN_IDENTITY="$IDENTITY" \
TOUCHBARA_APP_OUT="$RELEASE_DIR" \
TOUCHBARA_VERSION_FILE="$VERSION_FILE" \
    "$ROOT/scripts/build_app.sh" || die "scripts/build_app.sh failed"
APP="$RELEASE_DIR/Touchbara.app"
if [ ! -d "$APP" ]; then
    die "the build did not produce $APP"
fi

echo "== notarize and staple the app"
ditto -c -k --keepParent "$APP" "$WORK/Touchbara-app.zip" || die "ditto could not archive the app"
notarize "$WORK/Touchbara-app.zip" app
xcrun stapler staple "$APP" || die "stapler could not staple the app"
xcrun stapler validate "$APP" || die "the stapled ticket of the app does not validate"
spctl -a -t exec -vv "$APP" || die "Gatekeeper does not accept the app"

echo "== disk image: sign, notarize and staple"
STAGE="$WORK/dmg"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/Touchbara.app" || die "could not copy the app into the disk image folder"
ln -s /Applications "$STAGE/Applications" || die "could not add the Applications link"
stage_dmg_layout "$STAGE" "$ROOT" || exit 1
# Built and checked in the work folder. It moves into build/release only after the appcast passes, so a run that
# stops before then leaves no disk image under the release name.
DMG="$WORK/Touchbara.dmg"
hdiutil create -volname "$DMG_VOLUME_NAME" -fs "$DMG_FILESYSTEM" -srcfolder "$STAGE" -ov -format UDZO "$DMG" \
    || die "hdiutil could not build the disk image"
codesign --sign "$IDENTITY" --timestamp "$DMG" || die "codesign could not sign the disk image"
notarize "$DMG" dmg
xcrun stapler staple "$DMG" || die "stapler could not staple the disk image"
xcrun stapler validate "$DMG" || die "the stapled ticket of the disk image does not validate"
spctl -a -t open --context context:primary-signature -vv "$DMG" || die "Gatekeeper does not accept the disk image"

echo "== appcast from the disk image and its notes only"
FEED_DIR="$WORK/feed"
mkdir -p "$FEED_DIR"
cp "$DMG" "$FEED_DIR/Touchbara.dmg" || die "could not copy the disk image for the appcast"
cp "$WORK/notes.md" "$FEED_DIR/Touchbara.md" || die "could not copy the release notes"
"$GENERATE_APPCAST" --maximum-deltas 0 --embed-release-notes \
    --download-url-prefix "$DOWNLOAD_PREFIX$APP_VERSION/" "$FEED_DIR" || die "generate_appcast failed"
if [ ! -f "$FEED_DIR/appcast.xml" ]; then
    die "generate_appcast wrote no appcast.xml"
fi
check_appcast_signed "$FEED_DIR/appcast.xml" || exit 1
mv "$DMG" "$RELEASE_DIR/Touchbara.dmg" || die "could not write the disk image into $RELEASE_DIR"
cp "$FEED_DIR/appcast.xml" "$RELEASE_DIR/appcast.xml" || die "could not write the appcast"

echo "== release artifacts, not uploaded"
echo "disk image: $RELEASE_DIR/Touchbara.dmg"
echo "appcast: $RELEASE_DIR/appcast.xml"
echo "version: $APP_VERSION (build $APP_BUILD)"
echo "built commit: $HEAD_SHA"
if [ "$REHEARSAL_MODE" -eq 1 ]; then
    echo "rehearsal build, not a release"
fi
