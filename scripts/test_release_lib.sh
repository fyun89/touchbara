#!/usr/bin/env bash
# Tests for scripts/release_lib.sh (the version file, the release mode switch, the plist stamp, the change log, the tags,
# the appcast signatures, the notary result, the update key and the signing identity), for the refusal paths of
# scripts/release.sh, and for end-to-end runs of scripts/release.sh on fake tools (no Keychain, network, signing or
# notarization). Plain assertions that run on bash 3.2 and need plutil and git (macOS). The first failing check stops
# the run with a non-zero exit and prints its name. Each check states its input, the expected result and why it matters.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
LIB="$HERE/release_lib.sh"

if [ ! -f "$LIB" ]; then
    echo "FAIL: $LIB does not exist" >&2
    exit 1
fi
# shellcheck source=scripts/release_lib.sh
. "$LIB"

# The caller's environment must not leak into the checks: clear the release inputs and the version variables.
unset TOUCHBARA_FEED_URL TOUCHBARA_ED_PUBLIC_KEY TOUCHBARA_SIGN_IDENTITY
unset APP_VERSION APP_BUILD
# Repository location variables, which a hook or an outer command can export, would point the fixture commands at the
# real repository (its objects, index or refs). The fixtures must only ever touch their own folders, so every variable
# that git itself lists as repository-local is cleared here, before the first fixture command runs.
git_local_vars="$(git rev-parse --local-env-vars)"
if [ -z "$git_local_vars" ]; then
    echo "FAIL: git lists no repository-local variables, so the fixtures could reach another repository" >&2
    exit 1
fi
while IFS= read -r git_var; do
    unset "$git_var"
done <<< "$git_local_vars"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

FEED_URL="https://updates.example.test/appcast.xml"
PUBLIC_KEY="placeholder-public-key"
IDENTITY="placeholder-identity"

CASE=""
STATUS=0
OUT=""

fail_check() {
    echo "FAIL: $CASE: $1" >&2
    exit 1
}

# Runs a command and records its exit status in STATUS and its combined output in OUT, without ending the run.
attempt() {
    if OUT="$("$@" 2>&1)"; then
        STATUS=0
    else
        STATUS=$?
    fi
}

expect_status() {   # EXPECTED: the last attempt must have exited with this status
    if [ "$1" -ne "$STATUS" ]; then
        fail_check "exit status $STATUS, expected $1; output: $OUT"
    fi
}

expect_text() {     # TEXT: the last attempt's output must contain this text
    case "$OUT" in
        *"$1"*) ;;
        *) fail_check "output does not contain '$1'; output: $OUT" ;;
    esac
}

expect_value() {    # LABEL EXPECTED ACTUAL
    if [ "$2" != "$3" ]; then
        fail_check "$1 is '$3', expected '$2'"
    fi
}

# Writes CONTENT exactly, with no added newline, to NAME in the work folder.
write_file() {      # NAME CONTENT
    printf '%s' "$2" > "$WORK/$1"
}

# A plist as build_app.sh writes it before stamping: version 0.1.0, build 1 and one static key.
write_plist() {     # NAME
    cat > "$WORK/$1" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
PLIST
}

plist_value() {     # PLIST KEY: the raw value of a key
    plutil -extract "$2" raw -o - "$WORK/$1"
}

plist_type() {      # PLIST KEY: the plist type of a key, such as bool or string
    plutil -type "$2" "$WORK/$1"
}

expect_bool() {     # PLIST KEY EXPECTED (true or false): a plist boolean with that value
    expect_value "$2 type" "bool" "$(plist_type "$1" "$2")"
    expect_value "$2" "$3" "$(plist_value "$1" "$2")"
}

expect_no_update_keys() {   # PLIST: no key in the plist starts with SU
    local xml
    xml="$(plutil -convert xml1 -o - "$WORK/$1")"
    case "$xml" in
        *"<key>SU"*) fail_check "$1 holds a key that starts with SU" ;;
    esac
}

# Sets the three release inputs. The word unset leaves an input undefined; an empty string defines it as empty.
set_release_inputs() {   # FEED KEY IDENTITY
    unset TOUCHBARA_FEED_URL TOUCHBARA_ED_PUBLIC_KEY TOUCHBARA_SIGN_IDENTITY
    if [ "$1" != unset ]; then export TOUCHBARA_FEED_URL="$1"; fi
    if [ "$2" != unset ]; then export TOUCHBARA_ED_PUBLIC_KEY="$2"; fi
    if [ "$3" != unset ]; then export TOUCHBARA_SIGN_IDENTITY="$3"; fi
}

test_read_version_parses_the_good_file() {
    # Input: a version file with VERSION=0.2.0 and BUILD=4 on two lines.
    # Expected: APP_VERSION is 0.2.0 and APP_BUILD is 4.
    # Why: these two values are what the app reports and what Sparkle compares.
    write_file good.env 'VERSION=0.2.0
BUILD=4
'
    read_version "$WORK/good.env"
    expect_value "APP_VERSION" "0.2.0" "$APP_VERSION"
    expect_value "APP_BUILD" "4" "$APP_BUILD"
}

test_read_version_accepts_a_last_line_without_a_newline() {
    # Input: VERSION=0.2.0 and BUILD=4, with no newline after BUILD=4.
    # Expected: the same values as the good file, with no error.
    # Why: many editors leave off the final newline, and that must not stop the build.
    write_file no-newline.env 'VERSION=0.2.0
BUILD=4'
    read_version "$WORK/no-newline.env"
    expect_value "APP_VERSION" "0.2.0" "$APP_VERSION"
    expect_value "APP_BUILD" "4" "$APP_BUILD"
}

test_read_version_rejects_a_missing_file() {
    # Input: a path with no file behind it.
    # Expected: exit 1 and a message that says the version file was not found.
    # Why: a build with no version must stop, not stamp an empty or old version.
    attempt read_version "$WORK/absent.env"
    expect_status 1
    expect_text "version file not found"
}

test_read_version_rejects_a_two_part_version() {
    # Input: VERSION=0.2 and BUILD=4.
    # Expected: exit 1 and a message that says VERSION must be N.N.N.
    # Why: the app and Sparkle both expect three parts, so 0.2 must never reach the plist.
    write_file short-version.env 'VERSION=0.2
BUILD=4
'
    attempt read_version "$WORK/short-version.env"
    expect_status 1
    expect_text "VERSION must be N.N.N"
}

test_read_version_rejects_a_zero_build() {
    # Input: VERSION=0.2.0 and BUILD=0.
    # Expected: exit 1 and a message that says BUILD must be a positive whole number.
    # Why: Sparkle compares build numbers, and 0 cannot be a release that replaces an earlier build.
    write_file zero-build.env 'VERSION=0.2.0
BUILD=0
'
    attempt read_version "$WORK/zero-build.env"
    expect_status 1
    expect_text "BUILD must be a positive whole number"
}

test_read_version_rejects_a_build_that_is_not_a_number() {
    # Input: VERSION=0.2.0 and BUILD=x.
    # Expected: exit 1 and the same BUILD message.
    # Why: a word in the build number would be stamped as it is, and Sparkle could not compare it.
    write_file word-build.env 'VERSION=0.2.0
BUILD=x
'
    attempt read_version "$WORK/word-build.env"
    expect_status 1
    expect_text "BUILD must be a positive whole number"
}

test_read_version_rejects_a_missing_build_line() {
    # Input: only VERSION=0.2.0.
    # Expected: exit 1 and a message that asks for exactly one VERSION and one BUILD line.
    # Why: a half-written file must fail, not stamp a build number from nowhere.
    write_file no-build.env 'VERSION=0.2.0
'
    attempt read_version "$WORK/no-build.env"
    expect_status 1
    expect_text "exactly one VERSION and one BUILD line"
}

test_read_version_rejects_a_repeated_key() {
    # Input: VERSION=0.2.0, BUILD=4 and a second BUILD=5.
    # Expected: exit 1 and the same message about exactly one of each line.
    # Why: two build numbers would leave it unclear which one ships.
    write_file repeated.env 'VERSION=0.2.0
BUILD=4
BUILD=5
'
    attempt read_version "$WORK/repeated.env"
    expect_status 1
    expect_text "exactly one VERSION and one BUILD line"
}

test_read_version_rejects_an_unknown_line() {
    # Input: VERSION=0.2.0, BUILD=4 and an extra NAME=Touchbara line.
    # Expected: exit 1 and a message that names the unexpected line.
    # Why: the file holds exactly two keys, so a stray line is a typo that must not pass silently.
    write_file extra.env 'VERSION=0.2.0
BUILD=4
NAME=Touchbara
'
    attempt read_version "$WORK/extra.env"
    expect_status 1
    expect_text "unexpected line"
}

test_read_version_never_runs_a_command_in_the_file() {
    # Input: a VERSION line holding a command substitution that would create a marker file.
    # Expected: exit 1 and no marker file.
    # Why: the version file is data. Sourcing it would run whatever its lines hold.
    printf "VERSION=\$(touch %s/ran)\nBUILD=4\n" "$WORK" > "$WORK/injected.env"
    attempt read_version "$WORK/injected.env"
    expect_status 1
    if [ -e "$WORK/ran" ]; then
        fail_check "the command inside the version file ran"
    fi
}

test_read_version_accepts_the_shipped_version_file() {
    # Input: version.env in the repository.
    # Expected: it reads without error and gives a version and a build.
    # Why: the build reads this file on every run, so a broken edit must fail here first.
    read_version "$ROOT/version.env"
    if [ -z "$APP_VERSION" ] || [ -z "$APP_BUILD" ]; then
        fail_check "version.env gave an empty version or build"
    fi
}

test_release_mode_is_local_when_no_release_input_is_set() {
    # Input: none of the three release inputs is defined.
    # Expected: exit 0 and the word local.
    # Why: a plain developer build stays local and never starts the updater.
    set_release_inputs unset unset unset
    attempt release_mode
    expect_status 0
    expect_value "mode" "local" "$OUT"
}

test_release_mode_is_release_when_every_input_has_a_value() {
    # Input: the feed address, the public key and the signing identity, all with values.
    # Expected: exit 0 and the word release.
    # Why: a release build writes the update keys and signs with the release identity.
    set_release_inputs "$FEED_URL" "$PUBLIC_KEY" "$IDENTITY"
    attempt release_mode
    expect_status 0
    expect_value "mode" "release" "$OUT"
}

test_release_mode_fails_when_only_one_input_is_set() {
    # Input: only the feed address, then only the public key, then only the identity.
    # Expected: each time exit 1 and a message that the inputs are partly set.
    # Why: a partial set must stop the build. Falling back to local would ship a release that never updates.
    set_release_inputs "$FEED_URL" unset unset
    attempt release_mode
    expect_status 1
    expect_text "partly set"
    set_release_inputs unset "$PUBLIC_KEY" unset
    attempt release_mode
    expect_status 1
    expect_text "partly set"
    set_release_inputs unset unset "$IDENTITY"
    attempt release_mode
    expect_status 1
    expect_text "partly set"
}

test_release_mode_fails_when_only_two_inputs_are_set() {
    # Input: the feed address and the public key, with the identity undefined.
    # Expected: exit 1 and a message that the inputs are partly set.
    # Why: two of three is still a partial set, and the missing identity must not be skipped.
    set_release_inputs "$FEED_URL" "$PUBLIC_KEY" unset
    attempt release_mode
    expect_status 1
    expect_text "partly set"
}

test_release_mode_fails_when_an_input_is_defined_but_empty() {
    # Input: all three defined, with the signing identity empty.
    # Expected: exit 1 and a message that names TOUCHBARA_SIGN_IDENTITY.
    # Why: an empty value, such as a variable the caller forgot to fill, must stop the build. It must not quietly
    # produce a local app.
    set_release_inputs "$FEED_URL" "$PUBLIC_KEY" ""
    attempt release_mode
    expect_status 1
    expect_text "TOUCHBARA_SIGN_IDENTITY must be set to a non-empty value"
}

test_stamp_plist_local_writes_the_version_and_no_update_key() {
    # Input: VERSION=0.2.0 and BUILD=4 read from a version file; a plist holding 0.1.0 and build 1; mode local.
    # Expected: the plist reads 0.2.0 and 4, and no key in it starts with SU.
    # Why: a local build must never carry an update key, so it can never start the updater.
    write_file good.env 'VERSION=0.2.0
BUILD=4
'
    read_version "$WORK/good.env"
    write_plist app.plist
    stamp_plist "$WORK/app.plist" local
    expect_value "CFBundleShortVersionString" "0.2.0" "$(plist_value app.plist CFBundleShortVersionString)"
    expect_value "CFBundleVersion" "4" "$(plist_value app.plist CFBundleVersion)"
    expect_no_update_keys app.plist
}

test_stamp_plist_release_writes_the_six_update_keys() {
    # Input: VERSION=0.2.0 and BUILD=4 read from a version file; all three release inputs set; mode release.
    # Expected: SUFeedURL and SUPublicEDKey hold the given values; SUEnableAutomaticChecks is true,
    # SUAllowsAutomaticUpdates is false, SUVerifyUpdateBeforeExtraction is true and SURequireSignedFeed is true,
    # each as a plist boolean.
    # Why: these keys make the app check for updates, verify each download and feed, and ask before installing.
    write_file good.env 'VERSION=0.2.0
BUILD=4
'
    read_version "$WORK/good.env"
    write_plist app.plist
    set_release_inputs "$FEED_URL" "$PUBLIC_KEY" "$IDENTITY"
    stamp_plist "$WORK/app.plist" release
    expect_value "CFBundleShortVersionString" "0.2.0" "$(plist_value app.plist CFBundleShortVersionString)"
    expect_value "CFBundleVersion" "4" "$(plist_value app.plist CFBundleVersion)"
    expect_value "SUFeedURL" "$FEED_URL" "$(plist_value app.plist SUFeedURL)"
    expect_value "SUPublicEDKey" "$PUBLIC_KEY" "$(plist_value app.plist SUPublicEDKey)"
    expect_bool app.plist SUEnableAutomaticChecks true
    expect_bool app.plist SUAllowsAutomaticUpdates false
    expect_bool app.plist SUVerifyUpdateBeforeExtraction true
    expect_bool app.plist SURequireSignedFeed true
}

test_stamp_plist_release_turns_off_key_rotation_before_extraction() {
    # Input: VERSION=0.2.0 and BUILD=4 read from a version file; all three release inputs set; mode release.
    # Expected: SUAllowsKeyRotationBeforeExtraction is a plist boolean and is false.
    # Why: Sparkle reads a missing key as allowed. With it allowed, a disk image whose EdDSA check fails is still
    # accepted when its Developer ID team matches the running app, then unpacked, so the update key would not
    # protect disk images. False turns that fallback off (SUHost.m, AppInstaller.m, SUUpdateValidator.m).
    write_file good.env 'VERSION=0.2.0
BUILD=4
'
    read_version "$WORK/good.env"
    write_plist app.plist
    set_release_inputs "$FEED_URL" "$PUBLIC_KEY" "$IDENTITY"
    stamp_plist "$WORK/app.plist" release
    expect_bool app.plist SUAllowsKeyRotationBeforeExtraction false
}

test_stamp_plist_release_turns_off_the_signed_feed_fallback() {
    # Input: VERSION=0.2.0 and BUILD=4 read from a version file; all three release inputs set; mode release.
    # Expected: SUSignedFeedFailureExpirationInterval is a plist real (plutil type float) and reads 0.000000, which
    # is how plutil prints a real zero.
    # Why: without this key Sparkle accepts a feed whose signature failed, once 20 days have passed since the first
    # failure (SUAppcastDriver.m). A replaced appcast could then offer a disk image signed with the update key at the
    # same or a higher build. A zero refuses every feed whose signature fails.
    write_file good.env 'VERSION=0.2.0
BUILD=4
'
    read_version "$WORK/good.env"
    write_plist app.plist
    set_release_inputs "$FEED_URL" "$PUBLIC_KEY" "$IDENTITY"
    stamp_plist "$WORK/app.plist" release
    local key=SUSignedFeedFailureExpirationInterval
    expect_value "$key type" "float" "$(plist_type app.plist "$key")"
    expect_value "$key" "0.000000" "$(plist_value app.plist "$key")"
}

test_stamp_plist_release_refuses_a_missing_public_key_and_writes_nothing() {
    # Input: VERSION=0.2.0 and BUILD=4 read; TOUCHBARA_FEED_URL set and TOUCHBARA_ED_PUBLIC_KEY undefined; mode release.
    # Expected: exit 1 naming TOUCHBARA_ED_PUBLIC_KEY; the plist still reads 0.1.0 and holds no update key.
    # Why: a feed without its key is one no app can verify. Checking before the first write keeps the plist unchanged.
    write_file good.env 'VERSION=0.2.0
BUILD=4
'
    read_version "$WORK/good.env"
    write_plist app.plist
    set_release_inputs "$FEED_URL" unset unset
    attempt stamp_plist "$WORK/app.plist" release
    expect_status 1
    expect_text "TOUCHBARA_ED_PUBLIC_KEY must be set to a non-empty value"
    expect_value "CFBundleShortVersionString" "0.1.0" "$(plist_value app.plist CFBundleShortVersionString)"
    expect_no_update_keys app.plist
}

test_stamp_plist_release_refuses_an_empty_feed_address() {
    # Input: VERSION=0.2.0 and BUILD=4 read; TOUCHBARA_FEED_URL defined but empty; the key and identity set; mode release.
    # Expected: exit 1 naming TOUCHBARA_FEED_URL.
    # Why: an empty feed address would ship an app that points at nothing, so the build must stop instead.
    write_file good.env 'VERSION=0.2.0
BUILD=4
'
    read_version "$WORK/good.env"
    write_plist app.plist
    set_release_inputs "" "$PUBLIC_KEY" "$IDENTITY"
    attempt stamp_plist "$WORK/app.plist" release
    expect_status 1
    expect_text "TOUCHBARA_FEED_URL must be set to a non-empty value"
}

test_stamp_plist_refuses_an_unknown_mode() {
    # Input: VERSION=0.2.0 and BUILD=4 read; mode beta.
    # Expected: exit 1 and a message that the mode must be local or release.
    # Why: a typo in the mode must not stamp a local or a release build by accident.
    write_file good.env 'VERSION=0.2.0
BUILD=4
'
    read_version "$WORK/good.env"
    write_plist app.plist
    attempt stamp_plist "$WORK/app.plist" beta
    expect_status 1
    expect_text "mode must be local or release"
}

test_stamp_plist_needs_read_version_first() {
    # Input: APP_VERSION and APP_BUILD unset; a plist; mode local.
    # Expected: exit 1 and a message that asks for read_version first.
    # Why: stamping without a version read would write an empty or stale version into the app.
    unset APP_VERSION APP_BUILD
    write_plist app.plist
    attempt stamp_plist "$WORK/app.plist" local
    expect_status 1
    expect_text "call read_version first"
}

test_stamp_plist_refuses_a_missing_plist() {
    # Input: a plist path with no file behind it; VERSION=0.2.0 and BUILD=4 read; mode local.
    # Expected: exit 1 and a message that names the missing plist.
    # Why: the build must not claim to have stamped a bundle that is not there.
    write_file good.env 'VERSION=0.2.0
BUILD=4
'
    read_version "$WORK/good.env"
    attempt stamp_plist "$WORK/absent.plist" local
    expect_status 1
    expect_text "plist not found"
}

# Makes a git repository at DIR with one empty commit and no tags.
make_git_repo() {   # DIR
    git init -q "$1"
    git -C "$1" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false \
        commit -q --allow-empty -m "first commit"
}

# Adds each TAG to the repository at DIR, on its current commit.
tag_repo() {        # DIR TAG...
    local dir="$1" tag
    shift
    for tag in "$@"; do
        git -C "$dir" tag "$tag"
    done
}

# Makes a clean clone-like repository at DIR: the release script, its library and the version file, committed, with an
# origin that is a local path and not the public repository. A run of the release script here can only be refused,
# because the origin check stops it before any fetch.
make_release_clone() {   # DIR
    mkdir -p "$1/scripts"
    cp "$ROOT/scripts/release.sh" "$ROOT/scripts/release_lib.sh" "$1/scripts/"
    cp "$ROOT/version.env" "$1/version.env"
    git init -q "$1"
    git -C "$1" add -A
    git -C "$1" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false \
        commit -q -m "fixture"
    git -C "$1" remote add origin /srv/mirror/touchbara.git
}

# Writes a change log to NAME in the work folder. It holds 0.2.0 (build 4) with two bullets under sub-headings and
# 0.1.0 (build 1) with one bullet, so a check can tell the two sections apart.
write_changelog() {  # NAME
    cat > "$WORK/$1" <<'CHANGELOG'
# Changelog

Each release has a section headed `## VERSION (build BUILD)`, with Breaking, New and Fixed entries.

## 0.2.0 (build 4)

### New
- The app checks for updates.

### Fixed
- The mini screen keeps its opacity.

## 0.1.0 (build 1)

- The first release.
CHANGELOG
}

test_check_version_rose_passes_for_a_higher_version_and_build() {
    # Input: previous 0.2.0/4 and current 0.2.1/5.
    # Expected: exit 0.
    # Why: a release must raise both the version and the build number, or Sparkle cannot offer it as an update.
    attempt check_version_rose 0.2.0/4 0.2.1/5
    expect_status 0
}

test_check_version_rose_compares_parts_as_numbers() {
    # Input: previous 0.9.0/4 and current 0.10.0/5.
    # Expected: exit 0.
    # Why: 10 is higher than 9 as a number, although a plain text comparison would rank 0.10.0 below 0.9.0.
    attempt check_version_rose 0.9.0/4 0.10.0/5
    expect_status 0
}

test_check_version_rose_fails_for_the_same_version_and_build() {
    # Input: previous 0.2.0/4 and current 0.2.0/4.
    # Expected: exit 1 and a message that VERSION must rise.
    # Why: rebuilding the same release under the same number would hide the change from every installed copy.
    attempt check_version_rose 0.2.0/4 0.2.0/4
    expect_status 1
    expect_text "VERSION must rise"
}

test_check_version_rose_fails_when_the_version_is_lower() {
    # Input: previous 0.2.1/5 and current 0.2.0/6, with the build higher.
    # Expected: exit 1 and a message that VERSION must rise.
    # Why: a higher build with an older version would hand users a step backwards.
    attempt check_version_rose 0.2.1/5 0.2.0/6
    expect_status 1
    expect_text "VERSION must rise"
}

test_check_version_rose_fails_when_the_build_is_lower() {
    # Input: previous 0.2.0/4 and current 0.2.1/3, with the version higher.
    # Expected: exit 1 and a message that BUILD must rise.
    # Why: Sparkle compares build numbers, so a lower build would never be offered.
    attempt check_version_rose 0.2.0/4 0.2.1/3
    expect_status 1
    expect_text "BUILD must rise"
}

test_check_version_rose_fails_when_the_build_is_unchanged() {
    # Input: previous 0.2.0/4 and current 0.2.1/4, with the version higher.
    # Expected: exit 1 and a message that BUILD must rise.
    # Why: both numbers must rise, so a new version that keeps the old build is refused.
    attempt check_version_rose 0.2.0/4 0.2.1/4
    expect_status 1
    expect_text "BUILD must rise"
}

test_check_version_rose_rejects_a_pair_without_a_build() {
    # Input: the previous value 0.2.0 with no /BUILD part.
    # Expected: exit 1 and a message that the pair must read VERSION/BUILD.
    # Why: a malformed pair must stop the check, never pass by comparing only part of the value.
    attempt check_version_rose 0.2.0 0.2.1/5
    expect_status 1
    expect_text "expected VERSION/BUILD"
}

test_check_changelog_passes_for_a_section_with_a_bullet() {
    # Input: a change log whose 0.2.0 (build 4) section holds two bullets.
    # Expected: exit 0.
    # Why: a release needs its own section with at least one entry, and that section becomes the release notes.
    write_changelog log.md
    attempt check_changelog 0.2.0 4 "$WORK/log.md"
    expect_status 0
}

test_check_changelog_fails_when_the_section_is_missing() {
    # Input: the same change log, asked for 0.3.0 (build 5), which it does not hold.
    # Expected: exit 1 and a message that no section has that heading.
    # Why: a release without its own section would ship without release notes.
    write_changelog log.md
    attempt check_changelog 0.3.0 5 "$WORK/log.md"
    expect_status 1
    expect_text "no section headed '## 0.3.0 (build 5)'"
}

test_check_changelog_fails_for_the_wrong_build() {
    # Input: the same change log, asked for 0.2.0 with build 5, while its section says build 4.
    # Expected: exit 1 and a message that no section has the heading for build 5.
    # Why: the heading must name the build being shipped, so an old section cannot stand in for a new build.
    write_changelog log.md
    attempt check_changelog 0.2.0 5 "$WORK/log.md"
    expect_status 1
    expect_text "no section headed '## 0.2.0 (build 5)'"
}

test_check_changelog_fails_for_an_empty_section() {
    # Input: a change log whose 0.2.0 (build 4) heading has only prose, with no bullet, before the next heading.
    # Expected: exit 1 and a message that the section has no bullet.
    # Why: a section with no entries would give users release notes that say nothing about the update.
    write_file empty.md '## 0.2.0 (build 4)

Some prose without a bullet.

## 0.1.0 (build 1)

- The first release.
'
    attempt check_changelog 0.2.0 4 "$WORK/empty.md"
    expect_status 1
    expect_text "has no bullet"
}

test_check_changelog_fails_when_a_heading_is_repeated() {
    # Input: a change log with two sections headed 0.2.0 (build 4).
    # Expected: exit 1 and a message that more than one section has that heading.
    # Why: two sections for one build leave the release notes unclear, so the run stops instead of choosing one.
    write_file repeated.md '## 0.2.0 (build 4)

- One entry.

## 0.2.0 (build 4)

- Another entry.
'
    attempt check_changelog 0.2.0 4 "$WORK/repeated.md"
    expect_status 1
    expect_text "more than one section"
}

test_check_changelog_fails_for_a_missing_file() {
    # Input: a path with no change log behind it.
    # Expected: exit 1 and a message that the change log was not found.
    # Why: a release without a change log must stop before anything is built.
    attempt check_changelog 0.2.0 4 "$WORK/no-such-changelog.md"
    expect_status 1
    expect_text "changelog not found"
}

test_release_notes_hold_only_the_named_section() {
    # Input: the same change log, asked for the notes of 0.2.0 (build 4).
    # Expected: exit 0; the output holds the two 0.2.0 entries and neither the 0.1.0 entry nor its heading.
    # Why: the notes an update shows must describe that update only, not earlier releases.
    write_changelog log.md
    attempt release_notes 0.2.0 4 "$WORK/log.md"
    expect_status 0
    expect_text "The app checks for updates."
    expect_text "The mini screen keeps its opacity."
    case "$OUT" in
        *"The first release."*|*"## 0.1.0"*)
            fail_check "the notes hold text from another section: $OUT" ;;
    esac
}

test_release_notes_fail_for_a_missing_section() {
    # Input: the same change log, asked for 0.3.0 (build 5).
    # Expected: exit 1 and a message that no section has that heading.
    # Why: notes for a build without its own section would be empty or borrowed from another release.
    write_changelog log.md
    attempt release_notes 0.3.0 5 "$WORK/log.md"
    expect_status 1
    expect_text "no section headed '## 0.3.0 (build 5)'"
}

test_previous_tag_prints_nothing_when_there_are_no_tags() {
    # Input: a repository with one commit and no tags.
    # Expected: exit 0 and no output.
    # Why: an empty answer means there is no earlier release, so the release must be run with --first-release.
    make_git_repo "$WORK/tags-none"
    attempt previous_tag "$WORK/tags-none"
    expect_status 0
    expect_value "previous tag" "" "$OUT"
}

test_previous_tag_prints_the_only_tag() {
    # Input: a repository with one commit and the tag v0.1.0 on it.
    # Expected: exit 0 and the line v0.1.0.
    # Why: the one release tag is the previous version that the new build must beat.
    make_git_repo "$WORK/tags-one"
    tag_repo "$WORK/tags-one" v0.1.0
    attempt previous_tag "$WORK/tags-one"
    expect_status 0
    expect_value "previous tag" "v0.1.0" "$OUT"
}

test_previous_tag_prints_the_highest_version_of_two_tags() {
    # Input: a repository with the tags v0.9.0 and v0.10.0.
    # Expected: exit 0 and the line v0.10.0.
    # Why: the highest version must win, even where a plain text sort would put v0.9.0 last.
    make_git_repo "$WORK/tags-two"
    tag_repo "$WORK/tags-two" v0.9.0 v0.10.0
    attempt previous_tag "$WORK/tags-two"
    expect_status 0
    expect_value "previous tag" "v0.10.0" "$OUT"
}

test_check_first_release_passes_before_any_release_tag() {
    # Input: a repository with one commit and no tags.
    # Expected: exit 0.
    # Why: the first release has no earlier version to compare with, so --first-release is allowed.
    make_git_repo "$WORK/first-none"
    attempt check_first_release "$WORK/first-none"
    expect_status 0
}

test_check_first_release_is_refused_once_a_release_tag_exists() {
    # Input: a repository with the tag v0.2.0.
    # Expected: exit 1 and a message that --first-release is refused.
    # Why: a later release must compare with the tagged version, so skipping that check is refused.
    make_git_repo "$WORK/first-tagged"
    tag_repo "$WORK/first-tagged" v0.2.0
    attempt check_first_release "$WORK/first-tagged"
    expect_status 1
    expect_text "--first-release is refused"
}

# Writes a minimal appcast to NAME in the work folder: one item whose enclosure carries ENCLOSURE_ATTRIBUTE, then
# FEED_BLOCK after the channel. The values are placeholders, not real signatures.
write_appcast() {   # NAME ENCLOSURE_ATTRIBUTE FEED_BLOCK
    {
        echo '<?xml version="1.0" encoding="utf-8"?>'
        echo '<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">'
        echo '    <channel>'
        echo '        <item>'
        echo "            <enclosure url=\"https://github.com/fyun89/touchbara/releases/download/v0.2.0/Touchbara.dmg\" length=\"1024\" type=\"application/octet-stream\" $2/>"
        echo '        </item>'
        echo '    </channel>'
        echo '</rss>'
        if [ -n "$3" ]; then
            printf '%s\n' "$3"
        fi
    } > "$WORK/$1"
}

# Prints a feed signature block as generate_appcast writes it: an edSignature line with a value, a length line, then -->.
signed_feed_block() {
    printf '%s\n' '<!-- sparkle-signatures:' 'edSignature: ZmVlZC1zaWduZWQ=' 'length: 1234' '-->'
}

test_check_appcast_signed_passes_with_both_signatures() {
    # Input: an appcast whose enclosure has sparkle:edSignature and which ends with a closed feed signature block.
    # Expected: exit 0.
    # Why: SURequireSignedFeed needs the archive signature and the feed signature, so both must be present.
    write_appcast signed.xml 'sparkle:edSignature="YXJjaGl2ZS1zaWduYXR1cmU="' "$(signed_feed_block)"
    attempt check_appcast_signed "$WORK/signed.xml"
    expect_status 0
}

test_check_appcast_signed_fails_without_the_feed_signature() {
    # Input: an appcast with the enclosure signature and no feed signature block.
    # Expected: exit 1 and a message that the feed signature is missing.
    # Why: an app that requires signed feeds refuses an unsigned one, so no user would ever receive the update.
    write_appcast unsigned-feed.xml 'sparkle:edSignature="YXJjaGl2ZS1zaWduYXR1cmU="' ""
    attempt check_appcast_signed "$WORK/unsigned-feed.xml"
    expect_status 1
    expect_text "no feed signature"
}

test_check_appcast_signed_fails_without_the_enclosure_signature() {
    # Input: an appcast with a feed signature block and an enclosure that has no sparkle:edSignature.
    # Expected: exit 1 and a message that the enclosure has no sparkle:edSignature.
    # Why: the archive itself must carry its signature, or Sparkle cannot check the download.
    write_appcast no-enclosure-signature.xml "" "$(signed_feed_block)"
    attempt check_appcast_signed "$WORK/no-enclosure-signature.xml"
    expect_status 1
    expect_text "no sparkle:edSignature"
}

test_check_appcast_signed_fails_for_an_empty_enclosure_signature() {
    # Input: an enclosure with sparkle:edSignature="" and a closed feed signature block.
    # Expected: exit 1 and the same enclosure message.
    # Why: an empty attribute is no signature at all, so it must not pass as signed.
    write_appcast empty-enclosure.xml 'sparkle:edSignature=""' "$(signed_feed_block)"
    attempt check_appcast_signed "$WORK/empty-enclosure.xml"
    expect_status 1
    expect_text "no sparkle:edSignature"
}

test_check_appcast_signed_fails_for_an_empty_feed_signature() {
    # Input: a closed feed signature block whose edSignature line has no value.
    # Expected: exit 1 and a message that the feed signature is missing.
    # Why: a block with the label and no signature says nothing about the feed.
    write_appcast empty-feed.xml 'sparkle:edSignature="YXJjaGl2ZS1zaWduYXR1cmU="' \
        "$(printf '%s\n' '<!-- sparkle-signatures:' 'edSignature: ' 'length: 1234' '-->')"
    attempt check_appcast_signed "$WORK/empty-feed.xml"
    expect_status 1
    expect_text "no feed signature"
}

test_check_appcast_signed_fails_for_an_unclosed_feed_signature_block() {
    # Input: a feed signature block with a value but no closing -->.
    # Expected: exit 1 and the same feed message.
    # Why: a cut-off block, such as one from a truncated download, must not pass as a complete signature.
    write_appcast unclosed-feed.xml 'sparkle:edSignature="YXJjaGl2ZS1zaWduYXR1cmU="' \
        "$(printf '%s\n' '<!-- sparkle-signatures:' 'edSignature: ZmVlZC1zaWduZWQ=' 'length: 1234')"
    attempt check_appcast_signed "$WORK/unclosed-feed.xml"
    expect_status 1
    expect_text "no feed signature"
}

test_check_appcast_signed_fails_for_a_missing_file() {
    # Input: a path with no appcast behind it.
    # Expected: exit 1 and a message that the appcast was not found.
    # Why: a missing appcast means generate_appcast wrote nothing, and the release must stop there.
    attempt check_appcast_signed "$WORK/no-appcast.xml"
    expect_status 1
    expect_text "appcast not found"
}

# Writes a notary result to NAME in the work folder, shaped like the JSON that notarytool prints.
write_notary_json() {   # NAME STATUS
    cat > "$WORK/$1" <<NOTARY
{
  "id" : "11111111-2222-3333-4444-555555555555",
  "message" : "Processing complete",
  "status" : "$2"
}
NOTARY
}

test_notary_field_reads_accepted_from_the_json_result() {
    # Input: a notary result with status Accepted.
    # Expected: exit 0 and the word Accepted.
    # Why: the release stops unless the notary service accepted the archive, so the status must read back exactly.
    write_notary_json accepted.json Accepted
    attempt notary_field "$WORK/accepted.json" status
    expect_status 0
    expect_value "status" "Accepted" "$OUT"
}

test_notary_field_reads_an_invalid_status_as_text() {
    # Input: a notary result with status Invalid.
    # Expected: exit 0 and the word Invalid, which the release then refuses.
    # Why: the release compares the exact status, so a rejected archive reads back as something other than Accepted.
    write_notary_json invalid.json Invalid
    attempt notary_field "$WORK/invalid.json" status
    expect_status 0
    expect_value "status" "Invalid" "$OUT"
}

test_notary_field_fails_for_a_missing_key() {
    # Input: a notary result, asked for a key it does not hold.
    # Expected: exit 1.
    # Why: a missing status must read as a failure, never as an empty success.
    write_notary_json accepted.json Accepted
    attempt notary_field "$WORK/accepted.json" nope
    expect_status 1
}

test_notary_field_fails_for_text_that_is_not_json() {
    # Input: a file holding plain text, such as an error printed instead of a JSON result.
    # Expected: exit 1.
    # Why: a notary call that printed an error must not read as accepted.
    write_file not-json.txt 'Error: the credentials were rejected'
    attempt notary_field "$WORK/not-json.txt" status
    expect_status 1
}

test_public_key_is_the_one_key_line_in_the_output() {
    # Input: a generate_keys -p output with a header line, a blank line and one base64 key of 32 bytes.
    # Expected: exit 0 and the key alone.
    # Why: the key is written into the app's update settings, so any extra text would break the build.
    write_file keys.txt 'Public key (SUPublicEDKey value) for this key is:

ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopq=
'
    attempt public_key_from_output "$WORK/keys.txt"
    expect_status 0
    expect_value "public key" "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopq=" "$OUT"
}

test_public_key_fails_when_no_key_line_is_present() {
    # Input: a generate_keys output that says no key was found.
    # Expected: exit 1 and a message that the count is 0.
    # Why: without a key the appcast cannot be signed, so the release stops.
    write_file no-key.txt 'No existing signing key found!
'
    attempt public_key_from_output "$WORK/no-key.txt"
    expect_status 1
    expect_text "found 0"
}

test_public_key_fails_when_two_key_lines_are_present() {
    # Input: an output with two key-shaped lines.
    # Expected: exit 1 and a message that the count is 2.
    # Why: two candidate keys would leave it unclear which one the app should trust.
    write_file two-keys.txt 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopq=
ZYXWVUTSRQPONMLKJIHGFEDCBAzyxwvutsrqponmlkj=
'
    attempt public_key_from_output "$WORK/two-keys.txt"
    expect_status 1
    expect_text "found 2"
}

test_developer_id_prints_the_one_developer_id_application_hash() {
    # Input: a find-identity listing with an Apple Development identity and one Developer ID Application identity.
    # Expected: exit 0 and only the hash of the Developer ID Application identity.
    # Why: the release signs with that identity alone, and the certificate name is never printed.
    write_file identities.txt '  1) 1111111111111111111111111111111111111111 "Apple Development: Example Developer (TEAM000000)"
  2) 2222222222222222222222222222222222222222 "Developer ID Application: Example Developer (TEAM000000)"
     2 valid identities found
'
    attempt developer_id_from_listing "$WORK/identities.txt"
    expect_status 0
    expect_value "identity" "2222222222222222222222222222222222222222" "$OUT"
}

test_developer_id_fails_without_a_developer_id_application() {
    # Input: a listing with only an Apple Development identity.
    # Expected: exit 1 and a message that the count is 0.
    # Why: without a Developer ID the app cannot be notarized, so the release stops.
    write_file no-developer-id.txt '  1) 1111111111111111111111111111111111111111 "Apple Development: Example Developer (TEAM000000)"
     1 valid identities found
'
    attempt developer_id_from_listing "$WORK/no-developer-id.txt"
    expect_status 1
    expect_text "found 0"
}

test_developer_id_fails_when_two_developer_id_applications_are_listed() {
    # Input: a listing with two Developer ID Application identities.
    # Expected: exit 1 and a message that the count is 2.
    # Why: the release must not guess between two certificates; the caller chooses through TOUCHBARA_SIGN_IDENTITY.
    write_file two-developer-ids.txt '  1) 2222222222222222222222222222222222222222 "Developer ID Application: Example Developer (TEAM000000)"
  2) 3333333333333333333333333333333333333333 "Developer ID Application: Example Developer (TEAM111111)"
     2 valid identities found
'
    attempt developer_id_from_listing "$WORK/two-developer-ids.txt"
    expect_status 1
    expect_text "found 2"
}

test_origin_is_public_accepts_only_the_public_repository() {
    # Input: the public repository's URL in its HTTPS and SSH forms, with and without .git.
    # Expected: exit 0 for each.
    # Why: the public clone may use any of these forms, and each one names the public repository.
    local url
    for url in https://github.com/fyun89/touchbara.git https://github.com/fyun89/touchbara \
        git@github.com:fyun89/touchbara.git git@github.com:fyun89/touchbara \
        ssh://git@github.com/fyun89/touchbara.git; do
        attempt origin_is_public "$url"
        if [ "$STATUS" -ne 0 ]; then
            fail_check "$url was refused, expected it to be accepted"
        fi
    done
}

test_origin_is_public_refuses_any_other_repository() {
    # Input: a private repository of the owner (a sample name), a look-alike name, a plain HTTP address, another owner
    #   and a local path.
    # Expected: exit 1 for each.
    # Why: a release run against a private or look-alike repository would publish the wrong history.
    local url
    for url in https://github.com/fyun89/touchbara-sample.git https://github.com/fyun89/touchbara.git.example \
        http://github.com/fyun89/touchbara.git https://github.com/someone/touchbara.git /srv/mirror/touchbara.git; do
        attempt origin_is_public "$url"
        if [ "$STATUS" -ne 1 ]; then
            fail_check "$url gave exit $STATUS, expected 1 (refused)"
        fi
    done
}

test_release_script_publishes_to_the_public_feed_address() {
    # Input: scripts/release.sh.
    # Expected: it sets FEED_URL to the one public feed address.
    # Why: the feed address is fixed by the release design; a typo would ship builds that never find an update.
    if ! grep -q -F 'FEED_URL="https://github.com/fyun89/touchbara/releases/latest/download/appcast.xml"' \
        "$ROOT/scripts/release.sh"; then
        fail_check "scripts/release.sh does not set FEED_URL to the public feed address"
    fi
}

test_release_script_refuses_an_unknown_argument() {
    # Input: a clean clone and the flag --bogus.
    # Expected: exit 2 and a message that names the argument.
    # Why: a mistyped flag must stop the run, never fall through to a release build.
    make_release_clone "$WORK/unknown-flag"
    attempt bash "$WORK/unknown-flag/scripts/release.sh" --bogus
    expect_status 2
    expect_text "unknown argument: --bogus"
}

test_release_script_refuses_a_rehearsal_flag_without_a_file() {
    # Input: a clean clone and the flag --rehearsal with nothing after it.
    # Expected: exit 2 and a message that --rehearsal needs a version file.
    # Why: a rehearsal with no version file has nothing to build, so it must not start.
    make_release_clone "$WORK/no-file"
    attempt bash "$WORK/no-file/scripts/release.sh" --rehearsal
    expect_status 2
    expect_text "--rehearsal needs a version file"
}

test_release_script_refuses_first_release_combined_with_rehearsal() {
    # Input: a clean clone with both --first-release and --rehearsal pointing at a version file.
    # Expected: exit 2 and a message that the two flags cannot be combined.
    # Why: the flags skip different checks, so asking for both is ambiguous and the run must stop.
    make_release_clone "$WORK/both-flags"
    attempt bash "$WORK/both-flags/scripts/release.sh" --first-release --rehearsal "$WORK/both-flags/version.env"
    expect_status 2
    expect_text "cannot be combined"
}

test_release_script_refuses_a_rehearsal_file_inside_the_work_tree() {
    # Input: --rehearsal pointing at version.env inside the clone.
    # Expected: exit 1 and a message that the file must sit outside the work tree.
    # Why: a throwaway version inside the tree could be committed and mistaken for the real version.
    make_release_clone "$WORK/inside-tree"
    attempt bash "$WORK/inside-tree/scripts/release.sh" --rehearsal "$WORK/inside-tree/version.env"
    expect_status 1
    expect_text "outside the work tree"
}

test_release_script_refuses_a_dirty_tree() {
    # Input: a clean clone with one untracked file added.
    # Expected: exit 1 and a message that the working tree is not clean.
    # Why: a build from uncommitted files cannot be traced to a commit, so the run stops before anything else.
    make_release_clone "$WORK/dirty-tree"
    echo "stray" > "$WORK/dirty-tree/stray.txt"
    attempt bash "$WORK/dirty-tree/scripts/release.sh"
    expect_status 1
    expect_text "not clean"
}

test_release_script_refuses_an_origin_that_is_not_the_public_repository() {
    # Input: a clean clone whose origin is a local path, not the public repository.
    # Expected: exit 1 and a message that the origin is not the public repository.
    # Why: a release run from a private clone would publish the wrong history, so the run stops before any fetch.
    make_release_clone "$WORK/wrong-origin"
    attempt bash "$WORK/wrong-origin/scripts/release.sh"
    expect_status 1
    expect_text "origin is not the public repository"
}

test_stage_dmg_layout_copies_the_picture_and_the_layout_into_the_stage() {
    # Input: a root whose assets/dmg holds a picture and a stored layout, and an empty stage folder.
    # Expected: exit 0. The stage holds the picture at .background/background.tiff and the layout at .DS_Store, with the
    #   same bytes as the inputs.
    # Why: Finder shows the picture and places the icons only when both files sit at these names in the disk image.
    local root="$WORK/stage-ok" stage="$WORK/stage-ok-folder"
    mkdir -p "$root/assets/dmg" "$stage"
    printf 'picture bytes' > "$root/assets/dmg/background.tiff"
    printf 'layout bytes' > "$root/assets/dmg/DS_Store"
    attempt stage_dmg_layout "$stage" "$root"
    expect_status 0
    expect_value "picture in the stage" "picture bytes" "$(cat "$stage/.background/background.tiff")"
    expect_value "layout in the stage" "layout bytes" "$(cat "$stage/.DS_Store")"
}

test_stage_dmg_layout_refuses_a_missing_picture_and_copies_nothing() {
    # Input: a root with a stored layout and no picture, and an empty stage folder.
    # Expected: exit 1. The output names the missing picture, assets/dmg/background.tiff, and the stage holds no layout.
    # Why: a disk image without the picture opens as a plain window, so the release stops and names the missing file.
    local root="$WORK/stage-no-picture" stage="$WORK/stage-no-picture-folder"
    mkdir -p "$root/assets/dmg" "$stage"
    printf 'layout bytes' > "$root/assets/dmg/DS_Store"
    attempt stage_dmg_layout "$stage" "$root"
    expect_status 1
    expect_text "install window picture not found"
    expect_text "assets/dmg/background.tiff"
    if [ -e "$stage/.DS_Store" ]; then
        fail_check "the layout was copied although the picture is missing"
    fi
}

test_stage_dmg_layout_refuses_a_missing_layout_and_copies_nothing() {
    # Input: a root with a picture and no stored layout, and an empty stage folder.
    # Expected: exit 1. The output names the missing layout, assets/dmg/DS_Store, and the stage holds no picture.
    # Why: without the stored layout the icons are not placed, so the release stops and names the missing file.
    local root="$WORK/stage-no-layout" stage="$WORK/stage-no-layout-folder"
    mkdir -p "$root/assets/dmg" "$stage"
    printf 'picture bytes' > "$root/assets/dmg/background.tiff"
    attempt stage_dmg_layout "$stage" "$root"
    expect_status 1
    expect_text "install window layout not found"
    expect_text "assets/dmg/DS_Store"
    if [ -e "$stage/.background/background.tiff" ]; then
        fail_check "the picture was copied although the layout is missing"
    fi
}

test_stage_dmg_layout_refuses_an_empty_layout_and_copies_nothing() {
    # Input: a root with a picture and an empty stored layout (zero bytes), and an empty stage folder.
    # Expected: exit 1. The output names assets/dmg/DS_Store and says it is empty, and the stage holds no picture.
    # Why: an empty layout would ship a disk image with the default window and no message, so it is refused like a
    #   missing file.
    local root="$WORK/stage-empty-layout" stage="$WORK/stage-empty-layout-folder"
    mkdir -p "$root/assets/dmg" "$stage"
    printf 'picture bytes' > "$root/assets/dmg/background.tiff"
    : > "$root/assets/dmg/DS_Store"
    attempt stage_dmg_layout "$stage" "$root"
    expect_status 1
    expect_text "install window layout not found or empty"
    expect_text "assets/dmg/DS_Store"
    if [ -e "$stage/.background/background.tiff" ]; then
        fail_check "the picture was copied although the layout is empty"
    fi
}

test_stage_dmg_layout_refuses_an_empty_picture_and_copies_nothing() {
    # Input: a root with an empty picture (zero bytes) and a stored layout, and an empty stage folder.
    # Expected: exit 1. The output names assets/dmg/background.tiff and says it is empty, and the stage holds no layout.
    # Why: an empty picture would ship a disk image with no picture behind the icons, so it is refused before any copy.
    local root="$WORK/stage-empty-picture" stage="$WORK/stage-empty-picture-folder"
    mkdir -p "$root/assets/dmg" "$stage"
    : > "$root/assets/dmg/background.tiff"
    printf 'layout bytes' > "$root/assets/dmg/DS_Store"
    attempt stage_dmg_layout "$stage" "$root"
    expect_status 1
    expect_text "install window picture not found or empty"
    expect_text "assets/dmg/background.tiff"
    if [ -e "$stage/.DS_Store" ]; then
        fail_check "the layout was copied although the picture is empty"
    fi
}

test_check_layout_window_passes_for_a_layout_that_stores_the_window() {
    # Input: a layout holding the icon positions (Iloc), the view options (icvp) and the picture name background.tiff,
    #   which is stored as UTF-16 big endian, a zero byte before each character.
    # Expected: exit 0 and no output.
    # Why: a layout with all three records opens with the icons placed, the view set and the picture behind them.
    local layout="$WORK/layout-complete"
    printf 'Iloc\000\000\000\000icvp\000\000\000\000' > "$layout"
    printf '\000b\000a\000c\000k\000g\000r\000o\000u\000n\000d\000.\000t\000i\000f\000f' >> "$layout"
    attempt check_layout_window "$layout"
    expect_status 0
    expect_value "output" "" "$OUT"
}

test_check_layout_window_refuses_an_empty_layout_and_names_the_icon_positions() {
    # Input: an empty layout file (zero bytes), which is what a run leaves when Finder stored nothing.
    # Expected: exit 1. The output names Iloc, the icon positions.
    # Why: an empty layout would pass the later checks and ship a plain window, so the run stops before assets/dmg.
    local layout="$WORK/layout-empty"
    : > "$layout"
    attempt check_layout_window "$layout"
    expect_status 1
    expect_text "Iloc"
}

test_check_layout_window_refuses_a_layout_without_the_picture_name() {
    # Input: a layout with the icon positions and the view options, and no picture name.
    # Expected: exit 1. The output names background.tiff.
    # Why: a layout that Finder saved before it stored the picture opens with no background, so it is refused.
    local layout="$WORK/layout-no-picture"
    printf 'Iloc\000\000\000\000icvp\000\000\000\000' > "$layout"
    attempt check_layout_window "$layout"
    expect_status 1
    expect_text "background.tiff"
}

test_check_layout_window_refuses_a_layout_without_the_view_options() {
    # Input: a layout with the icon positions and the picture name, and no view options (icvp).
    # Expected: exit 1. The output names icvp.
    # Why: without the view options the window's settings are not stored, so the layout is refused.
    local layout="$WORK/layout-no-view"
    printf 'Iloc\000\000\000\000' > "$layout"
    printf '\000b\000a\000c\000k\000g\000r\000o\000u\000n\000d\000.\000t\000i\000f\000f' >> "$layout"
    attempt check_layout_window "$layout"
    expect_status 1
    expect_text "icvp"
}

test_check_layout_window_refuses_a_missing_file() {
    # Input: a path with no file behind it.
    # Expected: exit 1. The output says the layout was not found and names the path.
    # Why: a missing layout must fail with a named reason, never pass as an empty one.
    local layout="$WORK/layout-absent"
    attempt check_layout_window "$layout"
    expect_status 1
    expect_text "layout not found: $layout"
}

test_dmg_volume_name_is_touchbara_in_the_library() {
    # Input: scripts/release_lib.sh, sourced by this run.
    # Expected: DMG_VOLUME_NAME is Touchbara, the one volume name the release and the window layout share.
    # Why: the stored layout names the volume's files, so a different name would leave the picture reference unresolved
    #   and ship a plain window with no error.
    expect_value "DMG_VOLUME_NAME" "Touchbara" "${DMG_VOLUME_NAME:-}"
}

test_release_script_names_the_volume_from_the_library() {
    # Input: scripts/release.sh and scripts/dmg/make_layout.sh.
    # Expected: each script takes the volume name from DMG_VOLUME_NAME, and neither writes the name Touchbara itself.
    # Why: a second copy of the name could drift from the one the stored layout was made with, which would ship a plain
    #   window with no error.
    if ! grep -q -F -- "-volname \"\$DMG_VOLUME_NAME\"" "$ROOT/scripts/release.sh"; then
        fail_check "scripts/release.sh does not create the disk image with -volname \"\$DMG_VOLUME_NAME\""
    fi
    if grep -q -F -- '-volname Touchbara' "$ROOT/scripts/release.sh"; then
        fail_check "scripts/release.sh still writes the volume name Touchbara itself"
    fi
    if ! grep -q -F -- "VOLUME_NAME=\"\$DMG_VOLUME_NAME\"" "$ROOT/scripts/dmg/make_layout.sh"; then
        fail_check "scripts/dmg/make_layout.sh does not take its volume name from DMG_VOLUME_NAME"
    fi
    if grep -q -F -- 'VOLUME_NAME="Touchbara"' "$ROOT/scripts/dmg/make_layout.sh"; then
        fail_check "scripts/dmg/make_layout.sh still writes the volume name Touchbara itself"
    fi
}

# Tools a release run could call by name. Each one must resolve to its fake first on the fixture PATH.
FAKE_TOOLS="security codesign spctl hdiutil xcrun ditto swift gh git"
# The system utilities the release and its stand-ins call, as name:absolute-path. They are the only tools on the fixture
# PATH besides the fakes, and the absolute paths keep any wrapper on the user's PATH out of the runs.
SYSTEM_TOOLS="awk:/usr/bin/awk basename:/usr/bin/basename cat:/bin/cat cp:/bin/cp dirname:/usr/bin/dirname grep:/usr/bin/grep ln:/bin/ln ls:/bin/ls mkdir:/bin/mkdir mv:/bin/mv plutil:/usr/bin/plutil rm:/bin/rm tr:/usr/bin/tr"
# Network tools and desktop openers that must not resolve on the fixture PATH: a call to one of them would be a real call.
NOT_REACHABLE_TOOLS="curl wget ssh scp rsync nc open osascript"
# Calls that sign, build or read the Keychain. A release that refuses at one of its checks must make none of them.
SIGNING_CALLS='^(security|build_app|generate_keys|generate_appcast|ditto|xcrun|codesign|spctl|hdiutil) '
# Placeholder identity hash and public key, printed by the fake listing and the fake key output.
FAKE_HASH="0123456789ABCDEF0123456789ABCDEF01234567"
FAKE_KEY="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopq="
# The notary id and profile flags the fake xcrun answers with, and the release inputs the fixture expects.
NOTARY_ID="11111111-2222-3333-4444-555555555555"
NOTARY_FLAGS="--keychain-profile touchbara-notary --wait --output-format json"
FEED_ADDRESS="https://github.com/fyun89/touchbara/releases/latest/download/appcast.xml"
RELEASE_DOWNLOAD_PREFIX="https://github.com/fyun89/touchbara/releases/download/v0.2.0/"

# The PATH of a release run: the fake tools first, then the folder of system utilities made by make_system_tools.
fake_path() {       # BIN
    printf '%s:%s\n' "$1" "$WORK/system-tools"
}

# Links the system utilities of SYSTEM_TOOLS into WORK/system-tools. A tool not linked there is not found at all.
make_system_tools() {
    local pair
    mkdir -p "$WORK/system-tools"
    for pair in $SYSTEM_TOOLS; do
        ln -sf "${pair#*:}" "$WORK/system-tools/${pair%%:*}"
    done
}

# Writes the fake tools of a release run into BIN. Each fake appends its call to $FAKE_LOG. A call it does not expect is
# logged as UNEXPECTED and exits 97, which makes check_fake_calls fail the case. The fakes read and write files in the
# fixture only: no Keychain, network, signing or notary service is reachable from them.
write_fake_tools() {   # BIN
    local bin="$1" tool
    mkdir -p "$bin"
    cat > "$bin/security" <<'FAKE'
#!/bin/bash
# Only the listing of signing identities is allowed.
echo "security $*" >> "$FAKE_LOG"
if [ "$*" = "find-identity -v" ]; then
    cat "$FAKE_STATE/identities.txt"
    exit 0
fi
echo "UNEXPECTED security $*" >> "$FAKE_LOG"
exit 97
FAKE
    cat > "$bin/codesign" <<'FAKE'
#!/bin/bash
# Only the signing of the disk image, with one identity and a secure timestamp.
echo "codesign $*" >> "$FAKE_LOG"
case "$*" in
    "--sign "*" --timestamp "*)
        exit 0 ;;
esac
echo "UNEXPECTED codesign $*" >> "$FAKE_LOG"
exit 97
FAKE
    cat > "$bin/spctl" <<'FAKE'
#!/bin/bash
# Only the two Gatekeeper checks of the release: the app, and the disk image.
echo "spctl $*" >> "$FAKE_LOG"
case "$*" in
    "-a -t exec -vv "*|"-a -t open --context context:primary-signature -vv "*)
        exit 0 ;;
esac
echo "UNEXPECTED spctl $*" >> "$FAKE_LOG"
exit 97
FAKE
    cat > "$bin/hdiutil" <<'FAKE'
#!/bin/bash
# Only the one create call of the release, with its exact flags. It keeps a copy of the folder it is given in the state
# folder, so a case can check what the image would hold, and it writes a placeholder image to the path given last.
echo "hdiutil $*" >> "$FAKE_LOG"
case "$*" in
    "create -volname Touchbara -fs HFS+ -srcfolder "*" -ov -format UDZO "*)
        src=""
        prev=""
        for last; do
            if [ "$prev" = -srcfolder ]; then src="$last"; fi
            prev="$last"
        done
        rm -rf "$FAKE_STATE/staged"
        cp -R "$src" "$FAKE_STATE/staged"
        printf 'fake disk image\n' > "$last"
        exit 0 ;;
esac
echo "UNEXPECTED hdiutil $*" >> "$FAKE_LOG"
exit 97
FAKE
    cat > "$bin/ditto" <<'FAKE'
#!/bin/bash
# Only the zip call and the copy call of the release. Both touch local files only.
echo "ditto $*" >> "$FAKE_LOG"
if [ "$#" -eq 5 ] && [ "$1" = -c ] && [ "$2" = -k ] && [ "$3" = --keepParent ]; then
    printf 'fake archive\n' > "$5"
    exit 0
fi
if [ "$#" -eq 2 ] && [ "${1#-}" = "$1" ]; then
    cp -R "$1" "$2"
    exit 0
fi
echo "UNEXPECTED ditto $*" >> "$FAKE_LOG"
exit 97
FAKE
    cat > "$bin/xcrun" <<'FAKE'
#!/bin/bash
# The notary submit and log calls with the release profile, and the stapler checks. The submit answers with the status
# and exit status from the state folder (Accepted and 0 when unset). Nothing leaves the machine.
echo "xcrun $*" >> "$FAKE_LOG"
case "$*" in
    "notarytool submit "*" --keychain-profile touchbara-notary --wait --output-format json")
        status="$(cat "$FAKE_STATE/notary_status" 2> /dev/null || echo Accepted)"
        code="$(cat "$FAKE_STATE/notary_exit" 2> /dev/null || echo 0)"
        printf '{"id":"11111111-2222-3333-4444-555555555555","message":"Processing complete","status":"%s"}\n' "$status"
        exit "$code" ;;
    "notarytool log 11111111-2222-3333-4444-555555555555 --keychain-profile touchbara-notary")
        echo "notary log: fake"
        exit 0 ;;
    "stapler staple "*|"stapler validate "*)
        if [ "$#" -eq 3 ]; then exit 0; fi ;;
esac
echo "UNEXPECTED xcrun $*" >> "$FAKE_LOG"
exit 97
FAKE
    cat > "$bin/swift" <<'FAKE'
#!/bin/bash
# Never called: the build is stood in by the fixture's build script.
echo "UNEXPECTED swift $*" >> "$FAKE_LOG"
exit 97
FAKE
    cat > "$bin/gh" <<'FAKE'
#!/bin/bash
# Never called: the release publishes nothing.
echo "UNEXPECTED gh $*" >> "$FAKE_LOG"
exit 97
FAKE
    cat > "$bin/git" <<'FAKE'
#!/bin/bash
# fetch is answered locally: origin/main moves to HEAD, or to HEAD~1 when the state says behind. The reads the release
# makes run the real git on the fixture. Any other command, and every network command, is refused.
echo "git $*" >> "$FAKE_LOG"
sub="$1"
if [ "$1" = -C ]; then sub="$3"; fi
case "$sub" in
    fetch)
        if [ "$*" = "fetch --tags origin" ]; then
            target=HEAD
            if [ "$(cat "$FAKE_STATE/origin_main" 2> /dev/null)" = behind ]; then target=HEAD~1; fi
            "$FAKE_REAL_GIT" update-ref refs/remotes/origin/main "$target" || exit 1
            exit 0
        fi ;;
    status | rev-parse | show)
        exec "$FAKE_REAL_GIT" "$@" ;;
    tag)
        case "$*" in
            *"tag --list"*) exec "$FAKE_REAL_GIT" "$@" ;;
        esac ;;
    remote)
        case "$*" in
            *"remote get-url origin") exec "$FAKE_REAL_GIT" "$@" ;;
        esac ;;
esac
echo "UNEXPECTED git $*" >> "$FAKE_LOG"
exit 97
FAKE
    for tool in $FAKE_TOOLS; do
        chmod 755 "$bin/$tool"
    done
}

# Writes the build stand-in and the Sparkle tool stand-ins into the fixture DIR. release.sh looks for generate_keys and
# generate_appcast under DIR/.build (git-ignored) and for the build under DIR/scripts.
write_fixture_scripts() {   # DIR
    local sparkle="$1/.build/artifacts/sparkle/Sparkle/bin"
    mkdir -p "$sparkle"
    cat > "$1/scripts/build_app.sh" <<'BUILD'
#!/bin/bash
# Stands in for the real build: logs the release inputs it receives and writes a placeholder app.
echo "build_app FEED=$TOUCHBARA_FEED_URL KEY=$TOUCHBARA_ED_PUBLIC_KEY ID=$TOUCHBARA_SIGN_IDENTITY OUT=$TOUCHBARA_APP_OUT VF=$TOUCHBARA_VERSION_FILE" >> "$FAKE_LOG"
mkdir -p "$TOUCHBARA_APP_OUT/Touchbara.app/Contents"
printf 'fake app\n' > "$TOUCHBARA_APP_OUT/Touchbara.app/Contents/Info.plist"
BUILD
    cat > "$sparkle/generate_keys" <<'SPARKLE_TOOL'
#!/bin/bash
# Prints the fixture's public key for "-p". Every other call is refused, so no key is created or read from the Keychain.
echo "generate_keys $*" >> "$FAKE_LOG"
if [ "$*" = "-p" ]; then
    cat "$FAKE_STATE/public_key"
    exit 0
fi
echo "UNEXPECTED generate_keys $*" >> "$FAKE_LOG"
exit 97
SPARKLE_TOOL
    cat > "$sparkle/generate_appcast" <<'SPARKLE_TOOL'
#!/bin/bash
# Accepts the release's command line only, and logs the feed folder and the notes it is given. It writes an appcast with
# a signed enclosure, and a closed feed signature block unless the state folder holds feed_unsigned.
echo "generate_appcast $*" >> "$FAKE_LOG"
case "$*" in
    "--maximum-deltas 0 --embed-release-notes --download-url-prefix https://github.com/fyun89/touchbara/releases/download/v0.2.0/ "*)
        ;;
    *)
        echo "UNEXPECTED generate_appcast $*" >> "$FAKE_LOG"
        exit 97 ;;
esac
for feed; do :; done
echo "feed:$(ls -A "$feed" | tr '\n' ',')" >> "$FAKE_LOG"
while IFS= read -r note; do
    echo "note:$note" >> "$FAKE_LOG"
done < "$feed/Touchbara.md"
cat > "$feed/appcast.xml" <<'APPCAST'
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
    <channel>
        <item>
            <enclosure url="https://github.com/fyun89/touchbara/releases/download/v0.2.0/Touchbara.dmg"
                length="9" type="application/octet-stream" sparkle:edSignature="YXJjaGl2ZS1zaWduYXR1cmU="/>
        </item>
    </channel>
</rss>
APPCAST
if [ ! -f "$FAKE_STATE/feed_unsigned" ]; then
    cat >> "$feed/appcast.xml" <<'APPCAST'
<!-- sparkle-signatures:
edSignature: ZmVlZC1zaWduZWQ=
length: 1234
-->
APPCAST
fi
SPARKLE_TOOL
    chmod 755 "$1/scripts/build_app.sh" "$sparkle/generate_keys" "$sparkle/generate_appcast"
}

# Stages everything in DIR and commits it with MESSAGE, under a fixed identity with signing turned off.
commit_all() {      # DIR MESSAGE
    git -C "$1" add -A
    git -C "$1" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false commit -q -m "$2"
}

# Makes the throwaway repository DIR for a release run. Its fake tools are in DIR.bin, its fake state in DIR.state and
# its call log in DIR.calls, all outside the repository so the tree stays clean. The repository holds two commits:
# version 0.1.0 (build 1) with its change log, then version 0.2.0 (build 4) with a 0.2.0 section of one bullet. Its
# origin is the public repository, so the origin check passes and nothing is fetched. The first commit also holds the
# install window files in assets/dmg, as placeholder bytes, because the release copies both into its disk image.
make_stubbed_release_clone() {   # DIR
    local dir="$1"
    mkdir -p "$dir/scripts" "$dir.state" "$dir.home"
    : > "$dir.calls"
    make_system_tools
    write_fake_tools "$dir.bin"
    printf '  1) %s "Developer ID Application: Example Developer (TEAM000000)"\n     1 valid identities found\n' \
        "$FAKE_HASH" > "$dir.state/identities.txt"
    printf '%s\n' "$FAKE_KEY" > "$dir.state/public_key"
    cp "$ROOT/scripts/release.sh" "$ROOT/scripts/release_lib.sh" "$dir/scripts/"
    write_fixture_scripts "$dir"
    printf '.build/\nbuild/\n' > "$dir/.gitignore"
    mkdir -p "$dir/assets/dmg"
    printf 'fake picture\n' > "$dir/assets/dmg/background.tiff"
    printf 'fake layout\n' > "$dir/assets/dmg/DS_Store"
    printf 'VERSION=0.1.0\nBUILD=1\n' > "$dir/version.env"
    cat > "$dir/CHANGELOG.md" <<'CHANGELOG'
# Changelog

## 0.1.0 (build 1)

- The first release.
CHANGELOG
    git init -q "$dir"
    commit_all "$dir" "first release"
    git -C "$dir" remote add origin https://github.com/fyun89/touchbara.git
    printf 'VERSION=0.2.0\nBUILD=4\n' > "$dir/version.env"
    cat > "$dir/CHANGELOG.md" <<'CHANGELOG'
# Changelog

## 0.2.0 (build 4)

### New
- The app checks for updates.

## 0.1.0 (build 1)

- The first release.
CHANGELOG
    commit_all "$dir" "next release"
}

# Fails when a tool a release run could call would resolve to something other than its fake under the fixture PATH.
check_tools_resolve_to_fakes() {   # BIN
    local tool resolved
    for tool in $FAKE_TOOLS; do
        resolved="$(PATH="$(fake_path "$1")"; hash -r; command -v "$tool" || true)"
        if [ "$resolved" != "$1/$tool" ]; then
            fail_check "$tool resolves to '${resolved:-nothing}', not to its fake in $1"
        fi
    done
    check_not_reachable "$(fake_path "$1")"
}

# Fails when a network tool or desktop opener is found on PATH_VALUE. Such a tool would run for real, with no fake answering.
check_not_reachable() {   # PATH_VALUE
    local tool found
    for tool in $NOT_REACHABLE_TOOLS; do
        found="$(PATH="$1"; hash -r; command -v "$tool" || true)"
        if [ -n "$found" ]; then
            fail_check "$tool is reachable at '$found' on the fixture PATH"
        fi
    done
}

# Fails the case when a fake refused a call during the run: a call the release should not make, such as a real tool
# reached by name or a network command. A missing call log fails too.
check_fake_calls() {   # LOG
    local refused
    if [ ! -f "$1" ]; then
        fail_check "no call log at $1"
    fi
    refused="$(grep UNEXPECTED "$1" || true)"
    if [ -n "$refused" ]; then
        fail_check "a fake tool got a call it does not allow: $(printf '%s\n' "$refused" | head -n 1)"
    fi
}

# Runs scripts/release.sh in the fixture DIR with the arguments given, through its fake tools only. The PATH holds the
# fakes, then the system utilities, and the environment is cleared, with a throwaway HOME and no global git configuration,
# so the run reads nothing from the user's account. The call log is emptied first, so it holds this run only. Sets OUT and
# STATUS (through attempt), and STUB_DIR and STUB_LOG for the expect helpers below.
run_stubbed_release() {   # DIR [RELEASE_ARGS...]
    local dir="$1"
    shift
    STUB_DIR="$(cd "$dir" && pwd -P)"
    STUB_LOG="$dir.calls"
    : > "$STUB_LOG"
    check_tools_resolve_to_fakes "$dir.bin"
    attempt env -i HOME="$dir.home" PATH="$(fake_path "$dir.bin")" LANG=C \
        GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
        FAKE_LOG="$STUB_LOG" FAKE_STATE="$dir.state" FAKE_REAL_GIT="$(command -v git)" \
        "$BASH" "$STUB_DIR/scripts/release.sh" "$@"
    check_fake_calls "$STUB_LOG"
}

expect_call() {     # LINE: the call log of the last run must hold this line exactly
    if ! grep -q -F -x -- "$1" "$STUB_LOG"; then
        fail_check "no call '$1' in the log; the calls were: $(tr '\n' ';' < "$STUB_LOG")"
    fi
}

expect_no_call() {  # PATTERN: the call log of the last run must hold no line matching this extended pattern
    local found
    found="$(grep -E -- "$1" "$STUB_LOG" || true)"
    if [ -n "$found" ]; then
        fail_check "a call matching '$1' was made: $(printf '%s\n' "$found" | head -n 1)"
    fi
}

# A release that refuses at one of its checks must stop before any signing, build or Keychain call.
expect_no_signing_calls() {
    expect_no_call "$SIGNING_CALLS"
}

test_stubbed_release_refuses_a_version_that_does_not_rise() {
    # Input: a repository whose tag v0.2.0 is on HEAD, so the previous release is 0.2.0 (build 4), the same as the
    #   version being built. A plain run, without --first-release.
    # Expected: exit 1 and a message that VERSION must rise; no signing, build or Keychain call is made.
    # Why: a published version built again under the same number would hide the change from every installed copy.
    local dir="$WORK/stub-version-same"
    make_stubbed_release_clone "$dir"
    git -C "$dir" tag v0.2.0
    run_stubbed_release "$dir"
    expect_status 1
    expect_text "VERSION must rise"
    expect_no_signing_calls
}

test_stubbed_release_skips_the_version_check_only_with_first_release() {
    # Input: a repository with no release tag, run once without --first-release and once with it.
    # Expected: the first run exits 1 and says the first release needs --first-release, with no signing call. The second
    #   run exits 0 and reaches the signing identity step.
    # Why: --first-release is the only way past the version check, so a repository with no tag cannot ship by accident.
    local dir="$WORK/stub-first-skip"
    make_stubbed_release_clone "$dir"
    run_stubbed_release "$dir"
    expect_status 1
    expect_text "needs --first-release"
    expect_no_signing_calls
    run_stubbed_release "$dir" --first-release
    expect_status 0
    expect_call "security find-identity -v"
}

test_stubbed_release_refuses_first_release_once_a_tag_exists() {
    # Input: the tag v0.1.0 on the first commit, and a run with --first-release.
    # Expected: exit 1 and a message that --first-release is refused; no signing call.
    # Why: a later release must compare with the tagged version, so the skip is refused once any release tag exists.
    local dir="$WORK/stub-first-tagged"
    make_stubbed_release_clone "$dir"
    git -C "$dir" tag v0.1.0 HEAD~1
    run_stubbed_release "$dir" --first-release
    expect_status 1
    expect_text "--first-release is refused"
    expect_no_signing_calls
}

test_stubbed_release_refuses_an_appcast_without_the_feed_signature() {
    # Input: the tag v0.1.0 on the first commit, and a generate_appcast that writes no feed signature block.
    # Expected: exit 1 and a message about the missing feed signature. The appcast step ran, and no disk image or
    #   appcast sits under the release names.
    # Why: an app that requires signed feeds refuses an unsigned one, so the run must stop before anything is released.
    local dir="$WORK/stub-feed-unsigned" release_dir
    make_stubbed_release_clone "$dir"
    git -C "$dir" tag v0.1.0 HEAD~1
    : > "$dir.state/feed_unsigned"
    run_stubbed_release "$dir"
    expect_status 1
    expect_text "no feed signature"
    expect_call "feed:Touchbara.dmg,Touchbara.md,"
    release_dir="$STUB_DIR/build/release"
    if [ -e "$release_dir/Touchbara.dmg" ] || [ -e "$release_dir/appcast.xml" ]; then
        fail_check "a release file exists in $release_dir after the feed check failed"
    fi
}

test_stubbed_release_refuses_a_notarization_that_is_not_accepted() {
    # Input: the tag v0.1.0 on the first commit, and a notary service that answers Invalid with exit status 0.
    # Expected: exit 1 and a message that the app was not accepted. The notary log is requested, and no stapler,
    #   Gatekeeper, disk image or signing call follows.
    # Why: exit status 0 alone is not an accepted archive, so the run must read the status and stop on Invalid.
    local dir="$WORK/stub-notary-invalid"
    make_stubbed_release_clone "$dir"
    git -C "$dir" tag v0.1.0 HEAD~1
    printf 'Invalid' > "$dir.state/notary_status"
    printf '0' > "$dir.state/notary_exit"
    run_stubbed_release "$dir"
    expect_status 1
    expect_text "was not accepted"
    expect_text "status: Invalid"
    expect_call "xcrun notarytool log $NOTARY_ID --keychain-profile touchbara-notary"
    expect_no_call '^(xcrun stapler|spctl|hdiutil|codesign) '
}

test_stubbed_release_refuses_a_head_that_is_not_origin_main() {
    # Input: the tag v0.1.0 on the first commit, and a fetch that leaves origin/main one commit behind HEAD.
    # Expected: exit 1 and a message that HEAD is not origin/main. The fetch ran, and no signing call follows.
    # Why: the binary must come from the published main, so a commit that is not on origin stops the run.
    local dir="$WORK/stub-head-ahead"
    make_stubbed_release_clone "$dir"
    git -C "$dir" tag v0.1.0 HEAD~1
    printf 'behind' > "$dir.state/origin_main"
    run_stubbed_release "$dir"
    expect_status 1
    expect_text "HEAD is not origin/main"
    expect_call "git fetch --tags origin"
    expect_no_signing_calls
}

test_stubbed_release_refuses_a_changelog_section_without_a_bullet() {
    # Input: the tag v0.1.0 on the first commit, and a committed change log whose 0.2.0 (build 4) section holds prose only.
    # Expected: exit 1 and a message that the section has no bullet; no signing call follows.
    # Why: a release with no entries would ship release notes that say nothing about the update.
    local dir="$WORK/stub-changelog-empty"
    make_stubbed_release_clone "$dir"
    git -C "$dir" tag v0.1.0 HEAD~1
    cat > "$dir/CHANGELOG.md" <<'CHANGELOG'
# Changelog

## 0.2.0 (build 4)

Some prose without a bullet.

## 0.1.0 (build 1)

- The first release.
CHANGELOG
    commit_all "$dir" "empty 0.2.0 section"
    run_stubbed_release "$dir"
    expect_status 1
    expect_text "has no bullet"
    expect_no_signing_calls
}

test_stubbed_release_refuses_a_missing_install_window_picture() {
    # Input: the tag v0.1.0 on the first commit, and a committed repository whose assets/dmg holds no picture.
    # Expected: exit 1 and a message that the install window picture was not found. No hdiutil or codesign call is
    #   made, and no disk image is written under the release name.
    # Why: a disk image without the picture opens as a plain window, so the release must stop before it is made.
    local dir="$WORK/stub-no-picture" release_dir
    make_stubbed_release_clone "$dir"
    git -C "$dir" rm -q assets/dmg/background.tiff
    commit_all "$dir" "remove the picture"
    git -C "$dir" tag v0.1.0 HEAD~2
    run_stubbed_release "$dir"
    expect_status 1
    expect_text "install window picture not found"
    expect_no_call '^(hdiutil|codesign) '
    release_dir="$STUB_DIR/build/release"
    if [ -e "$release_dir/Touchbara.dmg" ]; then
        fail_check "a disk image was written under the release name"
    fi
}

test_stubbed_release_refuses_a_missing_install_window_layout() {
    # Input: the tag v0.1.0 on the first commit, and a committed repository whose assets/dmg holds no stored layout.
    # Expected: exit 1 and a message that the install window layout was not found. No hdiutil or codesign call is
    #   made, and no disk image is written under the release name.
    # Why: a disk image without the stored layout opens with its icons unplaced, so the release must stop before it.
    local dir="$WORK/stub-no-layout" release_dir
    make_stubbed_release_clone "$dir"
    git -C "$dir" rm -q assets/dmg/DS_Store
    commit_all "$dir" "remove the layout"
    git -C "$dir" tag v0.1.0 HEAD~2
    run_stubbed_release "$dir"
    expect_status 1
    expect_text "install window layout not found"
    expect_no_call '^(hdiutil|codesign) '
    release_dir="$STUB_DIR/build/release"
    if [ -e "$release_dir/Touchbara.dmg" ]; then
        fail_check "a disk image was written under the release name"
    fi
}

test_fake_tools_refuse_a_call_they_do_not_expect() {
    # Input: the fake security asked to dump the Keychain, the fake git asked to push, and the fake generate_keys asked
    #   to run with no -p flag, which would create a key.
    # Expected: each call exits 97 and is logged as UNEXPECTED, three times in all.
    # Why: a fake that accepted anything would let a Keychain, network or key call pass unseen.
    local dir="$WORK/meta-refuse"
    make_stubbed_release_clone "$dir"
    : > "$dir.calls"
    attempt env FAKE_LOG="$dir.calls" FAKE_STATE="$dir.state" "$dir.bin/security" dump-keychain
    expect_status 97
    attempt env FAKE_LOG="$dir.calls" FAKE_STATE="$dir.state" "$dir.bin/git" push origin HEAD
    expect_status 97
    attempt env FAKE_LOG="$dir.calls" FAKE_STATE="$dir.state" "$dir/.build/artifacts/sparkle/Sparkle/bin/generate_keys"
    expect_status 97
    expect_value "refused calls" "3" "$(grep -c UNEXPECTED "$dir.calls")"
}

test_fake_tools_fail_the_run_when_a_real_tool_would_be_reached() {
    # Input: a fake folder with no codesign fake; a PATH that holds the system utilities and /usr/bin (where curl lives);
    #   and a call log that holds one UNEXPECTED line.
    # Expected: the fake check exits 1 and names codesign; the network check exits 1 and names curl; the call check exits 1
    #   and names the refused call.
    # Why: a missing fake or a reachable network tool would let a real tool run, and a refused call must stop the case.
    #   Each must fail loudly.
    make_system_tools
    write_fake_tools "$WORK/meta-missing.bin"
    rm -f "$WORK/meta-missing.bin/codesign"
    attempt check_tools_resolve_to_fakes "$WORK/meta-missing.bin"
    expect_status 1
    expect_text "codesign resolves to"
    attempt check_not_reachable "/usr/bin:/bin"
    expect_status 1
    expect_text "curl is reachable"
    printf 'UNEXPECTED security dump-keychain\n' > "$WORK/meta-refused.calls"
    attempt check_fake_calls "$WORK/meta-refused.calls"
    expect_status 1
    expect_text "a fake tool got a call it does not allow: UNEXPECTED security dump-keychain"
}

test_stubbed_release_builds_the_artifacts_on_the_happy_path() {
    # Input: the tag v0.1.0 on the first commit, the 0.2.0 section in the change log, one Developer ID identity, and fake
    #   tools that accept the notary submissions.
    # Expected: exit 0. build/release holds the disk image and the appcast and no work folder. Each tool receives the
    #   release arguments: the notary profile with --wait, the disk image flags, the public feed address and the v0.2.0
    #   download prefix. The feed folder holds only the disk image and the notes. The identity is never printed.
    # Why: this pins the whole release flow on fake tools, so a step that breaks shows here before any real run.
    local dir="$WORK/stub-happy" release_dir work head_sha
    make_stubbed_release_clone "$dir"
    git -C "$dir" tag v0.1.0 HEAD~1
    run_stubbed_release "$dir"
    expect_status 0
    head_sha="$(git -C "$dir" rev-parse HEAD)"
    release_dir="$STUB_DIR/build/release"
    work="$release_dir/work"
    expect_text "disk image: $release_dir/Touchbara.dmg"
    expect_text "appcast: $release_dir/appcast.xml"
    expect_text "version: 0.2.0 (build 4)"
    expect_text "built commit: $head_sha"
    case "$OUT" in
        *"Example Developer"*|*"$FAKE_HASH"*) fail_check "the signing identity was printed: $OUT" ;;
    esac
    expect_call "security find-identity -v"
    expect_call "generate_keys -p"
    expect_call "build_app FEED=$FEED_ADDRESS KEY=$FAKE_KEY ID=$FAKE_HASH OUT=$release_dir VF=$STUB_DIR/version.env"
    expect_call "ditto -c -k --keepParent $release_dir/Touchbara.app $work/Touchbara-app.zip"
    expect_call "xcrun notarytool submit $work/Touchbara-app.zip $NOTARY_FLAGS"
    expect_call "xcrun stapler staple $release_dir/Touchbara.app"
    expect_call "xcrun stapler validate $release_dir/Touchbara.app"
    expect_call "spctl -a -t exec -vv $release_dir/Touchbara.app"
    expect_call "ditto $release_dir/Touchbara.app $work/dmg/Touchbara.app"
    expect_call "hdiutil create -volname Touchbara -fs HFS+ -srcfolder $work/dmg -ov -format UDZO $work/Touchbara.dmg"
    expect_call "codesign --sign $FAKE_HASH --timestamp $work/Touchbara.dmg"
    expect_call "xcrun notarytool submit $work/Touchbara.dmg $NOTARY_FLAGS"
    expect_call "xcrun stapler staple $work/Touchbara.dmg"
    expect_call "xcrun stapler validate $work/Touchbara.dmg"
    expect_call "spctl -a -t open --context context:primary-signature -vv $work/Touchbara.dmg"
    expect_call "generate_appcast --maximum-deltas 0 --embed-release-notes --download-url-prefix $RELEASE_DOWNLOAD_PREFIX $work/feed"
    expect_call "feed:Touchbara.dmg,Touchbara.md,"
    expect_call "note:- The app checks for updates."
    if [ ! -f "$release_dir/Touchbara.dmg" ] || [ ! -f "$release_dir/appcast.xml" ]; then
        fail_check "build/release does not hold the disk image and the appcast"
    fi
    if [ -e "$work" ]; then
        fail_check "the work folder $work was left behind"
    fi
}

test_stubbed_release_stages_the_install_window_before_the_disk_image() {
    # Input: the tag v0.1.0 on the first commit, and the install window files committed in assets/dmg.
    # Expected: exit 0. When hdiutil reads the disk image folder, the folder already holds the picture at
    #   .background/background.tiff and the layout at .DS_Store, with the committed bytes.
    # Why: the release copies both files in before the image is made, because an image made without them opens as a
    #   plain window.
    local dir="$WORK/stub-stage-window"
    make_stubbed_release_clone "$dir"
    git -C "$dir" tag v0.1.0 HEAD~1
    run_stubbed_release "$dir"
    expect_status 0
    expect_value "picture in the image folder" "fake picture" \
        "$(cat "$dir.state/staged/.background/background.tiff")"
    expect_value "layout in the image folder" "fake layout" "$(cat "$dir.state/staged/.DS_Store")"
}

test_stubbed_release_ignores_a_local_branch_named_origin_main() {
    # Input: origin/main one commit behind HEAD, and a local branch named origin/main that points at HEAD.
    # Expected: exit 1 and a message that HEAD is not origin/main; no signing call follows.
    # Why: git resolves a plain origin/main to the local branch before the remote-tracking ref, so the check must name
    #   refs/remotes/origin/main.
    local dir="$WORK/stub-stray-branch"
    make_stubbed_release_clone "$dir"
    git -C "$dir" tag v0.1.0 HEAD~1
    git -C "$dir" branch origin/main HEAD
    printf 'behind' > "$dir.state/origin_main"
    run_stubbed_release "$dir"
    expect_status 1
    expect_text "HEAD is not origin/main"
    expect_no_signing_calls
}

# Makes DIR the folder of a built app that names no user folder: a text plist and a binary with NUL bytes.
make_clean_app() {   # DIR
    mkdir -p "$1/Contents/MacOS" "$1/Contents/Resources"
    printf 'plain text, no user folder\n' > "$1/Contents/Info.plist"
    printf 'ab\0cd\0' > "$1/Contents/MacOS/Touchbara"
}

test_check_no_user_paths_passes_for_an_app_without_a_user_folder() {
    # Input: an app folder with a plist and a binary, and no /Users/ in either.
    # Expected: exit 0.
    # Why: a clean release must pass the gate, or every build would stop at it.
    make_clean_app "$WORK/clean-app"
    attempt check_no_user_paths "$WORK/clean-app"
    expect_status 0
}

test_check_no_user_paths_refuses_a_text_file_that_names_a_user_folder() {
    # Input: an app folder whose resource note holds the path /Users/example/build.
    # Expected: exit 1, and the output names the file.
    # Why: a path in a text resource leaks the build Mac's account name as much as a path in the binary does.
    make_clean_app "$WORK/text-app"
    printf 'built in /Users/example/build\n' > "$WORK/text-app/Contents/Resources/notes.txt"
    attempt check_no_user_paths "$WORK/text-app"
    expect_status 1
    expect_text "Contents/Resources/notes.txt"
}

test_check_no_user_paths_refuses_a_binary_that_names_a_user_folder() {
    # Input: a binary with NUL bytes around the path /Users/example/build/Touchbara.o.
    # Expected: exit 1, and the output names the binary.
    # Why: the leak is in a binary, and a scan that skips binary files (grep -I) would let it through.
    make_clean_app "$WORK/binary-app"
    printf 'ab\0/Users/example/build/Touchbara.o\0cd' > "$WORK/binary-app/Contents/MacOS/Touchbara"
    attempt check_no_user_paths "$WORK/binary-app"
    expect_status 1
    expect_text "Contents/MacOS/Touchbara"
}

test_check_no_user_paths_refuses_a_link_that_names_a_user_folder() {
    # Input: an app folder with a symbolic link whose target is /Users/example/build/Touchbara.
    # Expected: exit 1, and the output names the link.
    # Why: a link's target is a path inside the app, and a scan of file contents does not read it.
    make_clean_app "$WORK/link-app"
    ln -s /Users/example/build/Touchbara "$WORK/link-app/Contents/MacOS/Latest"
    attempt check_no_user_paths "$WORK/link-app"
    expect_status 1
    expect_text "Contents/MacOS/Latest"
}

test_check_no_user_paths_fails_for_a_missing_app_folder() {
    # Input: an app folder that does not exist.
    # Expected: exit 1, and the output names the folder.
    # Why: a gate that cannot look at the app must stop the build, not let it through.
    attempt check_no_user_paths "$WORK/no-such-app"
    expect_status 1
    expect_text "no-such-app"
}

# Runs check_no_user_paths with a readlink that always fails, as for a link that cannot be read. The subshell keeps the
# stand-in inside this one call.
check_with_unreadable_links() (   # APP_DIR
    readlink() { return 1; }
    check_no_user_paths "$1"
)

test_check_no_user_paths_refuses_a_link_it_cannot_read() {
    # Input: an app folder with a link that readlink cannot read (the stand-in fails, as for a link removed or locked).
    # Expected: exit 1, and the output names the link and says it cannot be read.
    # Why: a link that cannot be read must stop the gate. A silent pass would let a leaked target through.
    make_clean_app "$WORK/unreadable-link-app"
    ln -s Info.plist "$WORK/unreadable-link-app/Contents/MacOS/Latest"
    attempt check_with_unreadable_links "$WORK/unreadable-link-app"
    expect_status 1
    expect_text "cannot read the link"
    expect_text "Contents/MacOS/Latest"
}

# The tools that build_app.sh calls for real, linked into the fixture's own PATH (the release fixtures above keep theirs).
BUILD_SYSTEM_TOOLS="awk cat chmod cp dirname find grep mkdir plutil readlink rm sort tr"

# Writes the fake tools of a build_app.sh run into BIN. Each call is logged to $FAKE_LOG. swift answers the two calls the
# script makes; codesign and security answer nothing, so no identity is read and nothing is signed.
write_build_fakes() {   # BIN
    local bin="$1"
    mkdir -p "$bin"
    cat > "$bin/swift" <<'FAKE'
#!/bin/bash
# Build stand-in: the release build writes the executable from the state folder, with a Sparkle.framework folder beside it.
echo "swift $*" >> "$FAKE_LOG"
case "$*" in
    "build -c release --show-bin-path")
        mkdir -p "$FAKE_STATE/bin"
        echo "$FAKE_STATE/bin"
        exit 0 ;;
    "build -c release --product Touchbara"|"build -c release --product Touchbara "*)
        mkdir -p "$FAKE_STATE/bin/Sparkle.framework/Versions/B"
        cp "$FAKE_STATE/executable.txt" "$FAKE_STATE/bin/Touchbara"
        chmod 755 "$FAKE_STATE/bin/Touchbara"
        exit 0 ;;
esac
echo "UNEXPECTED swift $*" >> "$FAKE_LOG"
exit 97
FAKE
    cat > "$bin/strip" <<'FAKE'
#!/bin/bash
# Only the debug-map strip of the app copy is allowed. The executable is a text stand-in, so nothing is removed.
echo "strip $*" >> "$FAKE_LOG"
if [ "$1" = -S ]; then exit 0; fi
echo "UNEXPECTED strip $*" >> "$FAKE_LOG"
exit 97
FAKE
    cat > "$bin/ditto" <<'FAKE'
#!/bin/bash
# Copies the framework folder the build names, and logs the call.
echo "ditto $*" >> "$FAKE_LOG"
cp -R "$1" "$2"
FAKE
    cat > "$bin/codesign" <<'FAKE'
#!/bin/bash
# Logs the call and signs nothing: the fixture has no identity.
echo "codesign $*" >> "$FAKE_LOG"
exit 0
FAKE
    cat > "$bin/security" <<'FAKE'
#!/bin/bash
# Logs the call and lists no signing identity, so the build takes its ad hoc branch.
echo "security $*" >> "$FAKE_LOG"
exit 0
FAKE
    cat > "$bin/install_name_tool" <<'FAKE'
#!/bin/bash
# Logs the call. The executable is a text stand-in, so nothing is edited.
echo "install_name_tool $*" >> "$FAKE_LOG"
exit 0
FAKE
    chmod 755 "$bin/swift" "$bin/strip" "$bin/ditto" "$bin/codesign" "$bin/security" "$bin/install_name_tool"
}

# Writes the fixture of one build_app.sh run into DIR: the real script and release library of this checkout, the version
# file and the bundle inputs, with the fake tools of write_build_fakes on a PATH of their own. EXECUTABLE_TEXT is the text
# the fake swift writes as the release executable.
make_build_app_fixture() {   # DIR EXECUTABLE_TEXT
    local dir="$1" tool
    mkdir -p "$dir/scripts" "$dir/assets" "$dir.sys" "$dir.state"
    cp "$ROOT/scripts/build_app.sh" "$ROOT/scripts/release_lib.sh" "$dir/scripts/"
    cp "$ROOT/version.env" "$dir/"
    printf 'licence text\n' > "$dir/LICENSE"
    printf 'icon\n' > "$dir/assets/AppIcon.icns"
    printf '<svg/>\n' > "$dir/assets/MenuBarIcon.svg"
    printf 'notices\n' > "$dir/assets/THIRD-PARTY-LICENSES.txt"
    printf '%s\n' "$2" > "$dir.state/executable.txt"
    for tool in $BUILD_SYSTEM_TOOLS; do
        ln -sf "$(command -v "$tool")" "$dir.sys/$tool"
    done
    write_build_fakes "$dir.bin"
}

# Runs scripts/build_app.sh of the fixture DIR through its fake tools only, with a cleared environment, so no release input
# and no signing identity reaches the run. Sets OUT and STATUS (through attempt), and STUB_LOG for the expect helpers.
run_build_app() {   # DIR
    local dir="$1"
    STUB_LOG="$dir.calls"
    : > "$STUB_LOG"
    attempt env -i PATH="$dir.bin:$dir.sys" LANG=C FAKE_LOG="$STUB_LOG" FAKE_STATE="$dir.state" \
        TOUCHBARA_APP_OUT="$dir.out" "$BASH" "$dir/scripts/build_app.sh"
}

# The call log of the last build must hold this text inside one of its lines.
expect_call_text() {   # TEXT
    if ! grep -q -F -- "$1" "$STUB_LOG"; then
        fail_check "no call with '$1' in the log; the calls were: $(tr '\n' ';' < "$STUB_LOG")"
    fi
}

test_build_app_strips_the_debug_map_from_the_app_copy() {
    # Input: a fixture build whose release executable names no user folder.
    # Expected: exit 0; the swift build call passes no compiler path map; and the app's copy of the executable is
    #   stripped with -S.
    # Why: the debug map names the object and module files in .build. Without the strip, the release binary names the
    #   build Mac's folders, and with them the account name.
    make_build_app_fixture "$WORK/strip-copy" "clean build"
    run_build_app "$WORK/strip-copy"
    expect_status 0
    expect_no_call 'prefix-map'
    expect_call "strip -S $WORK/strip-copy.out/Touchbara.app/Contents/MacOS/Touchbara"
}

test_build_app_refuses_a_binary_that_names_a_user_folder_before_signing() {
    # Input: a fixture build whose release executable holds the path /Users/example/build.
    # Expected: exit 1, the executable is named, and no codesign call is made.
    # Why: a release that still names the build Mac must stop before it is signed or published.
    make_build_app_fixture "$WORK/leak" "built in /Users/example/build"
    run_build_app "$WORK/leak"
    expect_status 1
    expect_text "Contents/MacOS/Touchbara"
    expect_no_call '^codesign '
}

run_case() {        # NAME: runs one check and prints its name first
    CASE="$1"
    echo "case: $CASE"
    "$CASE"
}

run_case test_read_version_parses_the_good_file
run_case test_read_version_accepts_a_last_line_without_a_newline
run_case test_read_version_rejects_a_missing_file
run_case test_read_version_rejects_a_two_part_version
run_case test_read_version_rejects_a_zero_build
run_case test_read_version_rejects_a_build_that_is_not_a_number
run_case test_read_version_rejects_a_missing_build_line
run_case test_read_version_rejects_a_repeated_key
run_case test_read_version_rejects_an_unknown_line
run_case test_read_version_never_runs_a_command_in_the_file
run_case test_read_version_accepts_the_shipped_version_file
run_case test_release_mode_is_local_when_no_release_input_is_set
run_case test_release_mode_is_release_when_every_input_has_a_value
run_case test_release_mode_fails_when_only_one_input_is_set
run_case test_release_mode_fails_when_only_two_inputs_are_set
run_case test_release_mode_fails_when_an_input_is_defined_but_empty
run_case test_stamp_plist_local_writes_the_version_and_no_update_key
run_case test_stamp_plist_release_writes_the_six_update_keys
run_case test_stamp_plist_release_turns_off_key_rotation_before_extraction
run_case test_stamp_plist_release_turns_off_the_signed_feed_fallback
run_case test_stamp_plist_release_refuses_a_missing_public_key_and_writes_nothing
run_case test_stamp_plist_release_refuses_an_empty_feed_address
run_case test_stamp_plist_refuses_an_unknown_mode
run_case test_stamp_plist_needs_read_version_first
run_case test_stamp_plist_refuses_a_missing_plist
run_case test_check_version_rose_passes_for_a_higher_version_and_build
run_case test_check_version_rose_compares_parts_as_numbers
run_case test_check_version_rose_fails_for_the_same_version_and_build
run_case test_check_version_rose_fails_when_the_version_is_lower
run_case test_check_version_rose_fails_when_the_build_is_lower
run_case test_check_version_rose_fails_when_the_build_is_unchanged
run_case test_check_version_rose_rejects_a_pair_without_a_build
run_case test_check_changelog_passes_for_a_section_with_a_bullet
run_case test_check_changelog_fails_when_the_section_is_missing
run_case test_check_changelog_fails_for_the_wrong_build
run_case test_check_changelog_fails_for_an_empty_section
run_case test_check_changelog_fails_when_a_heading_is_repeated
run_case test_check_changelog_fails_for_a_missing_file
run_case test_release_notes_hold_only_the_named_section
run_case test_release_notes_fail_for_a_missing_section
run_case test_previous_tag_prints_nothing_when_there_are_no_tags
run_case test_previous_tag_prints_the_only_tag
run_case test_previous_tag_prints_the_highest_version_of_two_tags
run_case test_check_first_release_passes_before_any_release_tag
run_case test_check_first_release_is_refused_once_a_release_tag_exists
run_case test_check_appcast_signed_passes_with_both_signatures
run_case test_check_appcast_signed_fails_without_the_feed_signature
run_case test_check_appcast_signed_fails_without_the_enclosure_signature
run_case test_check_appcast_signed_fails_for_an_empty_enclosure_signature
run_case test_check_appcast_signed_fails_for_an_empty_feed_signature
run_case test_check_appcast_signed_fails_for_an_unclosed_feed_signature_block
run_case test_check_appcast_signed_fails_for_a_missing_file
run_case test_notary_field_reads_accepted_from_the_json_result
run_case test_notary_field_reads_an_invalid_status_as_text
run_case test_notary_field_fails_for_a_missing_key
run_case test_notary_field_fails_for_text_that_is_not_json
run_case test_public_key_is_the_one_key_line_in_the_output
run_case test_public_key_fails_when_no_key_line_is_present
run_case test_public_key_fails_when_two_key_lines_are_present
run_case test_developer_id_prints_the_one_developer_id_application_hash
run_case test_developer_id_fails_without_a_developer_id_application
run_case test_developer_id_fails_when_two_developer_id_applications_are_listed
run_case test_origin_is_public_accepts_only_the_public_repository
run_case test_origin_is_public_refuses_any_other_repository
run_case test_release_script_publishes_to_the_public_feed_address
run_case test_release_script_refuses_an_unknown_argument
run_case test_release_script_refuses_a_rehearsal_flag_without_a_file
run_case test_release_script_refuses_first_release_combined_with_rehearsal
run_case test_release_script_refuses_a_rehearsal_file_inside_the_work_tree
run_case test_release_script_refuses_a_dirty_tree
run_case test_release_script_refuses_an_origin_that_is_not_the_public_repository
run_case test_stage_dmg_layout_copies_the_picture_and_the_layout_into_the_stage
run_case test_stage_dmg_layout_refuses_a_missing_picture_and_copies_nothing
run_case test_stage_dmg_layout_refuses_a_missing_layout_and_copies_nothing
run_case test_stage_dmg_layout_refuses_an_empty_layout_and_copies_nothing
run_case test_stage_dmg_layout_refuses_an_empty_picture_and_copies_nothing
run_case test_check_layout_window_passes_for_a_layout_that_stores_the_window
run_case test_check_layout_window_refuses_an_empty_layout_and_names_the_icon_positions
run_case test_check_layout_window_refuses_a_layout_without_the_picture_name
run_case test_check_layout_window_refuses_a_layout_without_the_view_options
run_case test_check_layout_window_refuses_a_missing_file
run_case test_dmg_volume_name_is_touchbara_in_the_library
run_case test_release_script_names_the_volume_from_the_library
run_case test_stubbed_release_refuses_a_version_that_does_not_rise
run_case test_stubbed_release_skips_the_version_check_only_with_first_release
run_case test_stubbed_release_refuses_first_release_once_a_tag_exists
run_case test_stubbed_release_refuses_an_appcast_without_the_feed_signature
run_case test_stubbed_release_refuses_a_notarization_that_is_not_accepted
run_case test_stubbed_release_refuses_a_head_that_is_not_origin_main
run_case test_stubbed_release_refuses_a_changelog_section_without_a_bullet
run_case test_stubbed_release_refuses_a_missing_install_window_picture
run_case test_stubbed_release_refuses_a_missing_install_window_layout
run_case test_fake_tools_refuse_a_call_they_do_not_expect
run_case test_fake_tools_fail_the_run_when_a_real_tool_would_be_reached
run_case test_stubbed_release_builds_the_artifacts_on_the_happy_path
run_case test_stubbed_release_stages_the_install_window_before_the_disk_image
run_case test_stubbed_release_ignores_a_local_branch_named_origin_main
run_case test_check_no_user_paths_passes_for_an_app_without_a_user_folder
run_case test_check_no_user_paths_refuses_a_text_file_that_names_a_user_folder
run_case test_check_no_user_paths_refuses_a_binary_that_names_a_user_folder
run_case test_check_no_user_paths_refuses_a_link_that_names_a_user_folder
run_case test_check_no_user_paths_refuses_a_link_it_cannot_read
run_case test_check_no_user_paths_fails_for_a_missing_app_folder
run_case test_build_app_strips_the_debug_map_from_the_app_copy
run_case test_build_app_refuses_a_binary_that_names_a_user_folder_before_signing

echo "all release library checks passed"
