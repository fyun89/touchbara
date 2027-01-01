#!/usr/bin/env bash
# Release helpers for scripts/build_app.sh and scripts/release.sh: read the version file, pick the build mode, stamp the
# app's plist, and check the change log, the release tags, the appcast, the notary result, the update key and the identity.
# check_no_user_paths refuses an app folder that still names a user folder (/Users/) in any file or link.
# Sourcing this file only defines functions and the DMG_FILESYSTEM and DMG_VOLUME_NAME constants. It runs on bash 3.2
# and uses plutil, awk and git (macOS). A failing function prints a named reason on stderr and returns 1. Every failure
# path returns explicitly, so the result does not depend on the caller's set -e.

# The file system of every disk image the release makes and of the template the window layout is made on. The stored
# layout refers to the picture by its place on the volume, so every build uses the same format. It is exported because
# the scripts that source this file are the ones that read it.
export DMG_FILESYSTEM="HFS+"

# The volume name of every disk image the release makes and of the template the window layout is made on. The stored
# layout names the volume's files, so a different name would leave the picture reference unresolved, and the release
# would ship a plain window with no error. It is exported for the same reason as DMG_FILESYSTEM.
export DMG_VOLUME_NAME="Touchbara"

# Fails when a release input is empty. A release build needs a value for every input.
require_value() {   # NAME VALUE
    if [ -z "$2" ]; then
        echo "$1 must be set to a non-empty value for a release build" >&2
        return 1
    fi
}

# Reads VERSION and BUILD from FILE into APP_VERSION and APP_BUILD. The file is read line by line and never sourced,
# so no line can run a command. Accepted lines: VERSION=N.N.N, BUILD=N (a positive whole number with no leading zero)
# and blank lines. Each key appears exactly once. On failure both variables stay empty.
read_version() {
    local file="$1"
    local line version="" build="" version_count=0 build_count=0
    local version_re='^VERSION=([0-9]+\.[0-9]+\.[0-9]+)$'
    local build_re='^BUILD=([1-9][0-9]*)$'
    APP_VERSION=""
    APP_BUILD=""
    if [ ! -f "$file" ]; then
        echo "version file not found: $file" >&2
        return 1
    fi
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
            "")
                ;;
            VERSION=*)
                if [[ ! "$line" =~ $version_re ]]; then
                    echo "VERSION must be N.N.N (for example 0.2.0), got '${line#VERSION=}' in $file" >&2
                    return 1
                fi
                version="${BASH_REMATCH[1]}"
                version_count=$((version_count + 1))
                ;;
            BUILD=*)
                if [[ ! "$line" =~ $build_re ]]; then
                    echo "BUILD must be a positive whole number with no leading zero, got '${line#BUILD=}' in $file" >&2
                    return 1
                fi
                build="${BASH_REMATCH[1]}"
                build_count=$((build_count + 1))
                ;;
            *)
                echo "unexpected line in $file: '$line' (only VERSION= and BUILD= lines are allowed)" >&2
                return 1
                ;;
        esac
    done < "$file"
    if [ "$version_count" -ne 1 ] || [ "$build_count" -ne 1 ]; then
        echo "$file must hold exactly one VERSION and one BUILD line" >&2
        return 1
    fi
    APP_VERSION="$version"
    APP_BUILD="$build"
}

# Prints "release" when all three release inputs are defined and non-empty, and "local" when none is defined. Any
# other combination fails. "Defined" means set, even to an empty value: an empty input must stop a release build,
# never let it fall back to a local one.
release_mode() {
    local defined=0
    if [ -n "${TOUCHBARA_FEED_URL+x}" ]; then defined=$((defined + 1)); fi
    if [ -n "${TOUCHBARA_ED_PUBLIC_KEY+x}" ]; then defined=$((defined + 1)); fi
    if [ -n "${TOUCHBARA_SIGN_IDENTITY+x}" ]; then defined=$((defined + 1)); fi
    if [ "$defined" -eq 0 ]; then
        echo local
        return 0
    fi
    if [ "$defined" -ne 3 ]; then
        echo "release inputs are partly set (found $defined of 3): TOUCHBARA_FEED_URL, TOUCHBARA_ED_PUBLIC_KEY and TOUCHBARA_SIGN_IDENTITY must all be set, or none" >&2
        return 1
    fi
    require_value TOUCHBARA_FEED_URL "${TOUCHBARA_FEED_URL:-}" || return 1
    require_value TOUCHBARA_ED_PUBLIC_KEY "${TOUCHBARA_ED_PUBLIC_KEY:-}" || return 1
    require_value TOUCHBARA_SIGN_IDENTITY "${TOUCHBARA_SIGN_IDENTITY:-}" || return 1
    echo release
}

# Writes the eight update keys of a release build into PLIST: the feed address, the public key, checks on, automatic
# install off, signed downloads and signed feeds required, key rotation before extraction off, and a signed feed
# failure interval of 0. Key rotation off turns off Sparkle's fallback that accepts a disk image signed by the team
# when its EdDSA check fails, so every download must pass the update key check. A failure interval of 0 refuses a
# feed whose signature fails on every check. Sparkle's default would load such a feed 20 days after its first failed
# check. The inputs are checked by the caller.
write_update_keys() {   # PLIST
    plutil -replace SUFeedURL -string "$TOUCHBARA_FEED_URL" "$1" || return 1
    plutil -replace SUPublicEDKey -string "$TOUCHBARA_ED_PUBLIC_KEY" "$1" || return 1
    plutil -replace SUEnableAutomaticChecks -bool YES "$1" || return 1
    plutil -replace SUAllowsAutomaticUpdates -bool NO "$1" || return 1
    plutil -replace SUVerifyUpdateBeforeExtraction -bool YES "$1" || return 1
    plutil -replace SURequireSignedFeed -bool YES "$1" || return 1
    plutil -replace SUAllowsKeyRotationBeforeExtraction -bool NO "$1" || return 1
    plutil -replace SUSignedFeedFailureExpirationInterval -float 0 "$1" || return 1
}

# Stamps PLIST for MODE, which is local or release. Both modes write CFBundleShortVersionString and CFBundleVersion
# from APP_VERSION and APP_BUILD, so read_version must run first. Release also writes the update keys. Local writes
# no update key, so a local build never starts the updater. Every input is checked before the first write, so a
# failure leaves the plist as it was.
stamp_plist() {
    local plist="$1" mode="$2"
    if [ ! -f "$plist" ]; then
        echo "plist not found: $plist" >&2
        return 1
    fi
    if [ -z "${APP_VERSION:-}" ] || [ -z "${APP_BUILD:-}" ]; then
        echo "stamp_plist needs APP_VERSION and APP_BUILD: call read_version first" >&2
        return 1
    fi
    case "$mode" in
        local | release)
            ;;
        *)
            echo "stamp_plist mode must be local or release, got '$mode'" >&2
            return 1
            ;;
    esac
    if [ "$mode" = release ]; then
        require_value TOUCHBARA_FEED_URL "${TOUCHBARA_FEED_URL:-}" || return 1
        require_value TOUCHBARA_ED_PUBLIC_KEY "${TOUCHBARA_ED_PUBLIC_KEY:-}" || return 1
    fi
    plutil -replace CFBundleShortVersionString -string "$APP_VERSION" "$plist" || return 1
    plutil -replace CFBundleVersion -string "$APP_BUILD" "$plist" || return 1
    if [ "$mode" = release ]; then
        write_update_keys "$plist" || return 1
    fi
}

# Prints "VERSION BUILD" for a VERSION/BUILD pair, such as 0.2.0/4. Any other shape fails with a named reason.
split_pair() {   # PAIR
    local pair_re='^([0-9]+\.[0-9]+\.[0-9]+)/([1-9][0-9]*)$'
    if [[ ! "$1" =~ $pair_re ]]; then
        echo "expected VERSION/BUILD, such as 0.2.0/4, got '$1'" >&2
        return 1
    fi
    printf '%s %s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
}

# Returns 0 when version A is higher than version B. Both are N.N.N, and each part is compared as a number, so 0.10.0 is
# higher than 0.9.0. Equal versions return 1. The callers check the shape first (split_pair).
version_higher() {   # A B
    local -a a b
    local i
    IFS=. read -r -a a <<< "$1"
    IFS=. read -r -a b <<< "$2"
    for i in 0 1 2; do
        if [ $((10#${a[i]})) -gt $((10#${b[i]})) ]; then
            return 0
        fi
        if [ $((10#${a[i]})) -lt $((10#${b[i]})) ]; then
            return 1
        fi
    done
    return 1
}

# Passes when the release CURRENT follows PREVIOUS: both VERSION and BUILD must be higher. Each argument is a
# VERSION/BUILD pair, such as 0.2.0/4. A value that does not rise fails with a named reason.
check_version_rose() {   # PREVIOUS CURRENT
    local prev cur prev_version prev_build cur_version cur_build
    prev="$(split_pair "$1")" || return 1
    cur="$(split_pair "$2")" || return 1
    read -r prev_version prev_build <<< "$prev"
    read -r cur_version cur_build <<< "$cur"
    if ! version_higher "$cur_version" "$prev_version"; then
        echo "VERSION must rise: $cur_version is not higher than the previous $prev_version" >&2
        return 1
    fi
    if [ $((10#$cur_build)) -le $((10#$prev_build)) ]; then
        echo "BUILD must rise: $cur_build is not higher than the previous $prev_build" >&2
        return 1
    fi
    return 0
}

# Prints the body of the one section headed exactly "## VERSION (build BUILD)" in FILE: the lines after that heading, up
# to the next "## " heading. Fails when no section, or more than one, has that heading.
release_notes() {   # VERSION BUILD FILE
    local version_re='^[0-9]+\.[0-9]+\.[0-9]+$'
    local build_re='^[1-9][0-9]*$'
    local heading count
    if [[ ! "$1" =~ $version_re ]] || [[ ! "$2" =~ $build_re ]]; then
        echo "release notes need VERSION (N.N.N) and BUILD (a positive whole number), got '$1' and '$2'" >&2
        return 1
    fi
    if [ ! -f "$3" ]; then
        echo "changelog not found: $3" >&2
        return 1
    fi
    heading="## $1 (build $2)"
    count="$(awk -v heading="$heading" '
        { line = $0; sub(/[[:space:]]+$/, "", line) }
        line == heading { found++ }
        END { print found + 0 }
    ' "$3")" || return 1
    if [ "$count" -eq 0 ]; then
        echo "no section headed '$heading' in $3" >&2
        return 1
    fi
    if [ "$count" -gt 1 ]; then
        echo "more than one section headed '$heading' in $3" >&2
        return 1
    fi
    awk -v heading="$heading" '
        { line = $0; sub(/[[:space:]]+$/, "", line) }
        line ~ /^## / { inside = (line == heading); next }
        inside { print }
    ' "$3"
}

# Passes when the change log in FILE has the section for VERSION and BUILD, with at least one bullet that has text.
check_changelog() {   # VERSION BUILD FILE
    local body
    body="$(release_notes "$1" "$2" "$3")" || return 1
    if ! printf '%s\n' "$body" | awk '/^[-*][[:space:]]+[^[:space:]]/ { found = 1 } END { exit ((found) ? 0 : 1) }'; then
        echo "section '## $1 (build $2)' in $3 has no bullet" >&2
        return 1
    fi
    return 0
}

# Prints the highest v* tag of the repository at REPO, sorted by version so that v0.10.0 is above v0.9.0. Prints nothing
# when there is no such tag.
previous_tag() {   # REPO
    local tags first
    tags="$(git -C "$1" tag --list 'v*' --sort=-version:refname)" || return 1
    if [ -z "$tags" ]; then
        return 0
    fi
    IFS= read -r first <<< "$tags"
    printf '%s\n' "$first"
}

# Passes only when no v* release tag exists. --first-release skips the version check, so it is refused once a tag exists.
check_first_release() {   # REPO
    local tag
    tag="$(previous_tag "$1")" || return 1
    if [ -n "$tag" ]; then
        echo "--first-release is refused: release tag $tag already exists" >&2
        return 1
    fi
    return 0
}

# Passes when the appcast in FILE carries both signatures that SURequireSignedFeed needs: sparkle:edSignature on its
# enclosure (the archive signature), and the feed signature, an edSignature line with a value inside a
# "<!-- sparkle-signatures:" comment that closes with -->. generate_appcast writes that comment at the end of the file.
check_appcast_signed() {   # FILE
    if [ ! -f "$1" ]; then
        echo "appcast not found: $1" >&2
        return 1
    fi
    if ! grep -q -E 'sparkle:edSignature="[^"]+"' "$1"; then
        echo "appcast has no sparkle:edSignature on its enclosure: $1" >&2
        return 1
    fi
    if ! awk '
        /<!-- sparkle-signatures:/ { in_block = 1; next }
        in_block && /-->/ { in_block = 0; closed = 1 }
        in_block && /^[[:space:]]*edSignature:[[:space:]]*[^[:space:]]/ { signed = 1 }
        END { exit ((signed && closed) ? 0 : 1) }
    ' "$1"; then
        echo "appcast has no feed signature (an edSignature line inside a closed sparkle-signatures comment): $1" >&2
        return 1
    fi
    return 0
}

# Prints one top-level field of a notarytool JSON result, such as status or id. plutil reads JSON as well as plists, and
# it fails when the key is missing or the file is not JSON.
notary_field() {   # FILE KEY
    plutil -extract "$2" raw -o - "$1"
}

# Prints the one EdDSA public key in the output of generate_keys -p: a line of 32 bytes in base64, which is 43 characters
# and an equals sign. Fails when there are none or several, so a changed tool output stops the release.
public_key_from_output() {   # FILE
    local line key="" count=0
    local key_re='^[A-Za-z0-9+/]{43}=$'
    if [ ! -f "$1" ]; then
        echo "generate_keys output not found: $1" >&2
        return 1
    fi
    while IFS= read -r line || [ -n "$line" ]; do
        if [[ "$line" =~ $key_re ]]; then
            key="$line"
            count=$((count + 1))
        fi
    done < "$1"
    if [ "$count" -ne 1 ]; then
        echo "expected one public key line in the generate_keys output, found $count" >&2
        return 1
    fi
    printf '%s\n' "$key"
}

# Prints the SHA-1 hash of the one Developer ID Application identity in a security find-identity listing in FILE. The
# certificate name is never printed. Fails when there are none or several.
developer_id_from_listing() {   # FILE
    local line hash="" count=0
    local identity_re='^[[:space:]]*[0-9]+\)[[:space:]]+([0-9A-F]{40})[[:space:]]+"Developer ID Application: '
    if [ ! -f "$1" ]; then
        echo "identity listing not found: $1" >&2
        return 1
    fi
    while IFS= read -r line || [ -n "$line" ]; do
        if [[ "$line" =~ $identity_re ]]; then
            hash="${BASH_REMATCH[1]}"
            count=$((count + 1))
        fi
    done < "$1"
    if [ "$count" -ne 1 ]; then
        echo "expected exactly one Developer ID Application identity, found $count; set TOUCHBARA_SIGN_IDENTITY to choose" >&2
        return 1
    fi
    printf '%s\n' "$hash"
}

# Returns 0 when the origin URL names the public repository, over HTTPS or SSH, with or without .git. Any other URL
# returns 1, so a private or look-alike repository never passes.
origin_is_public() {   # URL
    local origin_re='^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)fyun89/touchbara(\.git)?$'
    [[ "$1" =~ $origin_re ]]
}

# Copies the install window into STAGE, the folder the disk image is made from: the picture to
# STAGE/.background/background.tiff and the stored layout to STAGE/.DS_Store, both read from ROOT/assets/dmg. Both
# files are checked before anything is copied, so a missing or empty file leaves STAGE as it was. The reason names the
# file, so a disk image never ships with the default window.
stage_dmg_layout() {   # STAGE ROOT
    local picture="$2/assets/dmg/background.tiff" layout="$2/assets/dmg/DS_Store"
    if [ ! -s "$picture" ]; then
        echo "install window picture not found or empty: $picture" \
            "(make it with: swift scripts/dmg/background.swift assets/dmg)" >&2
        return 1
    fi
    if [ ! -s "$layout" ]; then
        echo "install window layout not found or empty: $layout" \
            "(make it once with: scripts/dmg/make_layout.sh APP_BUNDLE)" >&2
        return 1
    fi
    mkdir -p "$1/.background" || return 1
    cp "$picture" "$1/.background/background.tiff" || return 1
    cp "$layout" "$1/.DS_Store" || return 1
}

# Checks the window records in FILE, a .DS_Store copied off the install window template. Finder stores the icon
# positions (Iloc), the view options (icvp) and the picture name (background.tiff) there. The picture name is UTF-16 big
# endian, so the zero bytes are removed before the names are searched. Returns 0 when all three are present. Otherwise
# it names the first one it lacks on stderr and returns 1, so a layout without the window is never saved.
check_layout_window() {   # FILE
    local record what
    if [ ! -f "$1" ]; then
        echo "layout not found: $1" >&2
        return 1
    fi
    for record in Iloc icvp background.tiff; do
        case "$record" in
            Iloc) what="the icon positions" ;;
            icvp) what="the view options" ;;
            *) what="the picture name" ;;
        esac
        if ! LC_ALL=C grep -a -q -F -e "$record" < <(LC_ALL=C tr -d '\000' < "$1"); then
            echo "the layout does not store $what ($record), so a disk image made from it would not show the" \
                "install window" >&2
            return 1
        fi
    done
}

# Checks that no file in the app folder APP_DIR names a user folder: none may hold /Users/, and no symbolic link may point
# into one. grep -a reads binaries as text, and -l prints only file names, so no binary is echoed. grep does not read
# a link's target, so the targets are read with readlink. Returns 0 when the app is clean. Otherwise it names each
# offending file on stderr and returns 1, so a build that still names the build Mac's folders never reaches signing.
check_no_user_paths() {   # APP_DIR
    local app_dir="$1" status=0 hits="" link target
    if [ ! -d "$app_dir" ]; then
        echo "check_no_user_paths: $app_dir is not a folder" >&2
        return 1
    fi
    hits="$(LC_ALL=C grep -r -l -a -F -- '/Users/' "$app_dir")" || status=$?
    if [ "$status" -gt 1 ]; then
        echo "check_no_user_paths: the scan of $app_dir failed (grep exit $status)" >&2
        return 1
    fi
    while IFS= read -r link; do
        target="$(readlink "$link")" || { echo "check_no_user_paths: cannot read the link $link" >&2; return 1; }
        case "$target" in
            */Users/*) hits="${hits:+$hits$'\n'}$link" ;;
        esac
    done < <(find "$app_dir" -type l)
    if [ -n "$hits" ]; then
        echo "the app still names a user folder (/Users/) in these files, so the build stops before signing:" >&2
        printf '%s\n' "$hits" >&2
        return 1
    fi
    return 0
}
