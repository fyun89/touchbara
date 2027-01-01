# Touchbara: developer and advanced notes

For what Touchbara does and how to use it, read [README.md](README.md). This file covers building from source, the settings file, the code, the checks, and the parts of Touchbara that are not finished.

## Contents

- [Unsupported use](#unsupported-use)
- [Requirements](#requirements)
- [Build and run](#build-and-run)
- [Permissions](#permissions)
- [After each rebuild](#after-each-rebuild)
- [Settings file (version 2)](#settings-file-version-2)
- [Bar layout](#bar-layout)
- [Groups, views and app presets](#groups-views-and-app-presets)
- [Edit Bar](#edit-bar)
- [Settings tabs](#settings-tabs)
- [Privacy: what is read, written and logged](#privacy-what-is-read-written-and-logged)
- [Private macOS interfaces and the mirror](#private-macos-interfaces-and-the-mirror)
- [Dock, full screen, displays and the window nudger](#dock-full-screen-displays-and-the-window-nudger)
- [Extending Touchbara](#extending-touchbara)
- [Tests and checks](#tests-and-checks)
- [Known limits (developer detail)](#known-limits-developer-detail)
- [Licence](#licence)

## Unsupported use

- Manual edits to `config.json`, custom or modified buttons, and modified builds are not supported. They can do harm. For example, a keystroke or text button with no app of its own acts on whatever app is in front of you.
- Touchbara is provided as is, without warranty. Sections 15 and 16 of the AGPL-3.0-only licence (`LICENSE`) apply.

## Requirements

- macOS 27 or later. `Package.swift` declares `.macOS(.v27)`. `scripts/build_app.sh` writes `LSMinimumSystemVersion` 27.0, and `scripts/check.sh` fails when the two disagree.
- Command Line Tools for Swift 6.4 or later (`Package.swift` declares `swift-tools-version: 6.4`).
- Stated here and not checked by the code: "Xcode is not needed." "Developed and checked on macOS 27 with Apple silicon." "The project has checked Touchbara on macOS 27.2 and 27.2.1." "Meant for a MacBook with a touch screen" (a design intent).
- The app uses private macOS interfaces (SkyLight and DFRFoundation, see below). For that reason it cannot ship on the App Store.

## Build and run

```sh
scripts/check.sh        # macOS floor, release library tests, build, tests, format lint, function length and complexity scan
scripts/build_app.sh    # builds build/Touchbara.app, signed with the Touchbara Dev certificate, or ad hoc without it
open build/Touchbara.app
```

`scripts/check.sh` runs these stages in order and ends with `all checks passed`:

1. **macOS floor**: the `.macOS` version in `Package.swift` must match `LSMinimumSystemVersion` in `build_app.sh`, which must be that version with `.0` added.
2. **Release library tests**: `scripts/test_release_lib.sh` tests `release_lib.sh`, the refusal paths of `release.sh`, and end-to-end runs of `release.sh` on fake tools, with no Keychain, network, signing or notarization.
3. **swift build**.
4. **swift test** with code coverage.
5. **swift format lint --strict** over `Sources` and `Tests`.
6. **Function length and complexity** over `Sources`, using `scripts/function_check.awk`. `MAX_FUNCTION_LINES` defaults to 50 and `MAX_COMPLEXITY` to 10.
7. **Coverage of TouchbaraCore**, informational only and not a gate.

Options:

- `COVERAGE_FILES="Sources/TouchbaraCore/Model/BarItem.swift" scripts/check.sh` also prints per-file coverage for the listed paths (space-separated). A report that fails fails the run.
- `TOUCHBARA_APP_OUT` sets another output folder for `build_app.sh`. The default is `build/`, and a relative path counts from the repository root. Example: `TOUCHBARA_APP_OUT=/tmp/touchbara-new scripts/build_app.sh`, so a new bundle can sit beside the running one. The script replaces only `Touchbara.app` inside that folder (`build_app.sh`). An empty value is refused (`build_app.sh`), and so is one that resolves to `/` (`build_app.sh`).

What `build_app.sh` does:

- It requires `LICENSE` and stops if the file is missing (`build_app.sh`). It copies `LICENSE` into the app as `Contents/Resources/LICENSE` (`build_app.sh`), where View Licence reads it.
- It copies `AppIcon.icns` and `MenuBarIcon.svg` into the app (`build_app.sh`).
- It writes `LSUIElement` true into the app's Info.plist (`build_app.sh`), so Touchbara has no Dock icon.
- It signs with the `Touchbara Dev` certificate when that certificate exists, and ad hoc otherwise (`build_app.sh`).

Other scripts:

- `scripts/make_icon.swift` packs `AppIcon.icns`. Run it from the repository root.
- `scripts/dmg/background.swift` draws the install window's picture, `assets/dmg/background.tiff`: run `swift scripts/dmg/background.swift assets/dmg` from the repository root. `scripts/dmg/make_layout.sh APP_BUNDLE` writes the window's layout, `assets/dmg/DS_Store`, by driving Finder. Its first run asks once for permission for the terminal to control Finder, and it writes the layout only when the layout names no home path and no user name. The maintainer runs both and commits `assets/dmg`, since `scripts/release.sh` stops at the disk image step while either file is missing.

### Version and release inputs

- `version.env` holds `VERSION` and `BUILD`, one per line. `build_app.sh` reads it and writes both into the app. `TOUCHBARA_VERSION_FILE` names another file.
- The first `swift build` downloads Sparkle 2.11.1, the update framework, from its GitHub package, so the first build needs network access. The version is pinned exactly in `Package.swift`, and only the `Touchbara` target uses it.
- A release build needs three inputs, all set or none: `TOUCHBARA_FEED_URL` (the appcast address), `TOUCHBARA_ED_PUBLIC_KEY` (the public half of the update key) and `TOUCHBARA_SIGN_IDENTITY` (the Developer ID signing identity). A partial set stops the build. A build with none of them is local: it writes no update key, so it never starts the updater.
- `scripts/release.sh` builds the signed, notarized disk image and the appcast. Outside the first release and rehearsal builds, it stops unless both numbers rise over the previous release. It runs only in the public clone, and it uploads nothing. Its disk image takes the install window from `assets/dmg`, and it stops while `assets/dmg/background.tiff` or `assets/dmg/DS_Store` is missing.

### Quit and a single copy

- Quit from the menu with **Quit Touchbara** (key q). Quitting restores the Dock space (`AppCoordinator.swift`).
- Quitting asks first when a draft would be lost. An Edit Bar draft with changes (a drag preview is not one) brings "Save changes to the bar?" with Save, Discard and Keep Editing, and unapplied Appearance changes then bring "Apply the appearance changes?" with Apply, Discard and Keep Editing. Keep Editing at either question stops the quit and leaves both drafts as they were. Nothing is written or dropped until both questions are answered. The menu item, Command-Q, logout, restart and shut down all follow this rule. A save or apply that does not finish keeps the app running and shows the alert "Touchbara did not quit." with the reason. The decision is `QuitFlow` in `Sources/TouchbaraSystem/QuitFlow.swift`, and the whole rule is under [Edit Bar](#edit-bar).
- Only one copy can run. A lock on `touchbara.lock` (`AppSupportPaths.swift`, taken with `flock`) makes a second launch print "Touchbara is already running." and exit with status 0. If the lock check itself fails, Touchbara prints "Touchbara could not check for another copy: ..." and exits with status 1 (`main.swift`). A crash releases the lock.
- Quitting does not restore a system Touch Bar status. That path runs only from a saved record, and only the unreachable mirror writes that record (see [Private macOS interfaces and the mirror](#private-macos-interfaces-and-the-mirror)).
- Logs go to the macOS system log (see [Privacy](#privacy-what-is-read-written-and-logged)).

## Permissions

Grant them in System Settings under Privacy and Security. The menu bar item lists any that are missing, with a button to the right pane.

| Permission | Needed for | Where it is used |
|------------|-----------|------------------|
| Accessibility | Keystrokes, media keys and typed text (refused without it); holding fn (counted only when trusted); the window nudger; the focused window's full-screen flag | `SystemActionBridge.requireAccessibility`, `FnKeyWatcher.swift`, `WindowNudgeService.swift`, `FocusedWindowAccessor.swift` |
| Screen Recording | Only the App Touch Bar mirror, which cannot start, so no feature that works today | `MirrorService.swift` requests it. The menu still lists it as missing (`StatusProblemEntries.swift`). |

The Accessibility menu row calls `AccessibilityPermission.requestWithPrompt` (`AppCoordinator.swift`). The Screen Recording menu row calls `ScreenRecordingPermission.request()` (`AppCoordinator.swift`).

## After each rebuild

When the local certificate `Touchbara Dev` exists, `build_app.sh` signs with it. The certificate stays the same across rebuilds, so macOS keeps the permissions. Without that certificate the script signs ad hoc, macOS treats each build as a new app and may ask again. If the permission switches stay on but do not work, reset them and grant them again:

```sh
tccutil reset Accessibility dev.touchbara.app
tccutil reset ScreenCapture dev.touchbara.app
```

To create the certificate, once per Mac:

1. Open Keychain Access.
2. In the menu, choose Keychain Access, Certificate Assistant, Create a Certificate.
3. Set Name to `Touchbara Dev`, Identity Type to Self Signed Root and Certificate Type to Code Signing, then choose Create.

The private key stays in your login keychain. Do not export or share the key. Any app signed with it and the identifier `dev.touchbara.app` gets the permissions you granted Touchbara. When macOS asks to use the key, choose Allow rather than Always Allow, so nothing can sign with it unnoticed. Choosing Deny stops the build. To retire the key, delete the certificate and its key in Keychain Access, then reset the permissions.

After the first build signed with the certificate, quit Touchbara, run both `tccutil reset` commands in the code block above, then open the app and grant both permissions again. `build_app.sh` prints which of the two signings it used.

## Settings file (version 2)

The file is `~/Library/Application Support/Touchbara/config.json`. If it is missing, Touchbara writes the defaults on first launch (`ConfigStore.swift`). The bar reads the file at launch and does not watch it, so a change made by hand shows after you quit and open Touchbara again. Edit Bar reads the file again when it starts.

Top-level keys (`ConfigDocument.swift`): `version`, `bar`, `appearance`, `groups`, `unused` and `integrations`. A small example:

```json
{
  "version": 2,
  "bar": {
    "height": 44,
    "returnSeconds": 10
  },
  "appearance": {
    "style": "glass",
    "labels": false,
    "glass": { "tint": "#3A7BD5" }
  }
}
```

Without `groups`, the two built-in groups are used (`ConfigStructure.swift`).

### Bar keys

(`BarForm.swift`; `LenientReader+BarFields.swift`)

| Key | Value | Default | A wrong value |
|-----|-------|---------|---------------|
| `height` | number from 30 to 60, in points | 40 | not a number, or outside 30 to 60: warned, and 40 is used for this run (`LenientReader.swift`) |
| `mainView` | a group id | the first group | not a group id: warned and not used. The bar then uses the first group, or Function Keys when the file has no groups (`MainView.swift`) |
| `secondaryGroup` | a group id | none | not a group id: warned and not used |
| `appMainViews` | object that maps a bundle id to a view id (text) | empty | not an object: warned, and no app views are used this run. A member that is not text is warned about. |
| `appViewsTakeOver` | `true` or `false` | `true` | other values: `true` is used |
| `returnSeconds` | number: 5, 7, 10, 30 or 60 | 5 | any other value: warned, and 5 is used (`LenientReader+BarFields.swift`) |
| `returnClicks` | text: `off`, `1`, `2` or `timer` | `1` | any other value: warned, and `1` is used |

The `returnClicks` words match the Go back choices. `off` means the timer is never. `1` and `2` are the click rules. `timer` means the timer only (`ReturnClicks.swift`).

### Appearance keys

(`ConfigDocument.swift`)

| Key | Value | Default | A wrong value |
|-----|-------|---------|---------------|
| `style` | `classic` or `glass` | `classic` | any other value gives `classic` |
| `labels` | `true` or `false` | `true` | shown |
| `classic.color` | `#RRGGBB` | black | the default, black |
| `classic.opacity` | number from 0.3 to 1 | 1 | warned, and 1 is used (`Appearance.swift`) |
| `glass.tint` | `#RRGGBB`, or `null` for no tint | no tint | no tint |

### Groups

`groups` holds 1 to 16 groups (`ConfigDocument.swift`). Each group has these keys (`ConfigDocument.swift`):

- `id`: lowercase ASCII letters and digits, in words joined by single hyphens (`GroupID.swift`). The id `touchbara-app-view` is reserved for the app view (`GroupID.swift`). The built-in groups use the ids `function-keys` and `media-keys`. New groups made in Settings never take a built-in id or `touchbara-app-view` (`EditSession+Groups.swift`).
- `name`: 1 to 24 characters.
- `symbol`: an SF Symbol name for the group's icon.
- `items`: the group's items, from left to right.

A file with no usable group is unusable. The example below replaces the two built-in groups with one group:

```json
{
  "version": 2,
  "groups": [
    {
      "id": "web",
      "name": "Web",
      "symbol": "globe",
      "items": [
        {
          "type": "button", "id": "safari", "title": "Safari", "symbol": "safari",
          "action": { "type": "openURL", "url": "file:///Applications/Safari.app" }
        }
      ]
    }
  ]
}
```

### Items

Keys (`BarItem+Coding.swift`):

| Key | Meaning |
|-----|---------|
| `type` | `button`, `toggle`, `slider` or `spacer` |
| `id` | required; must be unique, or the file is unusable |
| `title` | text on the item; empty by default |
| `symbol` | an SF Symbol name; none by default |
| `symbolColor` | `#RRGGBB`, used only with a `symbol` |
| `image` | `{"file": "name"}`, a picture in Touchbara's images folder |
| `width` | see Widths |
| `action` | for a `button`: see Actions |
| `setting` | for a `toggle` and a `slider`: see Settings |

`unused` holds items that are on no group. Edit Bar keeps removed custom items there so they can be added back. A value of the wrong kind makes the file unusable (`ConfigStructure.swift`).

`integrations` is an object and is empty for now.

### Actions

(`BarAction+Coding.swift`; `KeyModifier.swift`)

| `type` | Keys | Behaviour |
|--------|------|-----------|
| `keystroke` | `keyCode`; optional `modifiers` with any of `command`, `option`, `control`, `shift` | Needs Accessibility. |
| `mediaKey` | `key`: `playPause`, `next` or `previous` | Needs Accessibility. |
| `openURL` | `url` | Opens the URL with `NSWorkspace`. A file URL to an app bundle opens the app. A URL to a file ending in `.command`, `.tool` or `.sh` is rejected when the file is read, with "openURL cannot open a script" (`BarAction+Coding.swift`). |
| `switchGroup` | `group`: a group id | Handled by the app (`ActionDispatcher.swift`). The action bridge refuses it (`SystemActionBridge.swift`). |
| `typeText` | `text` | Needs Accessibility. Refused while Touchbara is in front or an unnamed process is in front (`PressGuard.swift`). |
| `runScript` | `path` | Refused, with "Script buttons run only from the bar" (`SystemActionBridge.swift`). No code in Sources starts a process. |
| `switchMode` | (version 1 only) | Rejected in version 2. |

### Settings

(`SettingID.swift`)

| `setting` | Kind | Used by |
|-----------|------|---------|
| `outputVolume` | level | a `slider`, through `AudioOutputControl.swift` |
| `outputMute` | flag | a `toggle`, through `AudioOutputControl.swift` |
| `keepDisplayAwake` | flag | a `toggle`, through `KeepAwakeControl.swift` |

### Widths

- A number gives a fixed width in points. `{"minimum": n, "preferred": m}` gives a flexible width: the item asks for `preferred` and shrinks toward `minimum` when the bar is full. `minimum` must be 0 or more and no more than `preferred` (`ItemWidth+Coding.swift`).
- Defaults (`ItemDefaults.swift`; `ItemKind.swift`): a button or toggle is 60 points (3 grid units). A spacer is 16 points. A slider is flexible, with minimum 120 and preferred 240.
- The grid unit is 22 points: a 16 point spacer plus the 6 point gap. `WidthUnits.width(units:)` returns units times 22, minus 6 (`WidthUnits.swift`). So 4 units is 82 points, which is the value the Width stepper in Settings shows.

### Saving and reading rules

- Reading (`LenientReader.swift`; `ConfigParser.swift`): a value of the wrong kind, or out of range, is warned about and takes its default for this run. The file still loads. A missing value or `null` takes the default silently.
- The config owner never writes over a value the reader warned about, or over a key that a write would drop (`ConfigOwner.swift`).
- Kept keys (`LenientReader+Keys.swift`): a key this version does not use, at the top level or in `bar`, `appearance`, `classic` or `glass`, is written back as it was read, with one warning. A key inside a group, an item or an action is not kept. It gets one warning and is dropped on the next save.
- Unusable files (`ConfigParser.swift`; `ConfigStructure.swift`): broken JSON; a file that is not an object; a missing, unknown or higher `version`; an unknown item type or action; duplicate ids; more than 16 groups; a group name that is empty or longer than 24 characters; no usable group; a `bar`, `appearance`, `classic`, `glass`, `groups` or `unused` value of the wrong kind. A config that cannot be read is never overwritten. The app uses the defaults in its place (`ConfigService.swift`), Edit Bar stays off, and the Appearance controls are disabled. The reason is kept for the menu (`ConfigService.swift`).
- Version 1 files: a version 1 file triggers a startup alert (`StartupAlertContent.swift`; `AlertStartupAsker.swift`). "Keep a backup and continue" sets the old file aside as `config.v1.json.bak`, then `config.v1-2.json.bak` up to `config.v1-99.json.bak` when a name is taken (`ConfigSetAside.swift`). "Quit and fix it myself" changes nothing. Replacing the file asks "Replace the old settings file?" with Cancel or Replace.
- Notifications (`ConfigNotifier.swift`): each warning, each unusable file and each save that went to a draft is shown once per problem per launch, as a macOS notification, when notifications are allowed. The notice names the file name and the value or reason, never the folder path. Notification permission is requested when a notice is first raised and the status is undetermined. When notifications are denied, the menu line is the only sign.
- Edit Bar's Save writes through `EditSave` (`EditSave.swift`; `ConfigOwner.saveEdit`, `ConfigOwner.swift`). Nothing is written when the draft equals the file that was loaded (`EditSave.swift`).
- Before the file is replaced, the previous file is copied to `config.json.bak` (`EditSave.swift`). The Functions tab's Save makes the same copy (`FunctionsDraft.swift`).
- The write happens only when the file is still the one the session started from. The check and the write are separate steps, so a change by another program between them is not caught. Otherwise the changes go to `config.draft.json` beside the file, then `config.draft-2.json` up to `config.draft-99.json`, and `config.json` is left alone (`EditSave.swift`; `ConfigStore.swift`).
- A symbolic link is edited where it points, so the link stays in place (`ConfigLocation.swift`; `ConfigStore.swift`).
- Settings the app changes by itself (pins, Default Group and Secondary Group choices, and return times) and Appearance Apply go through the config owner. `ConfigOwner.update` (`ConfigOwner.swift`) writes them without a `config.json.bak` copy. Apply writes only the `appearance` section. Appearance Apply runs through `AppCoordinator.applyAppearance` (`AppCoordinator.swift`).

## Bar layout

- The row keeps 14 points from each screen edge (`BarMargins.edgeInset`, `BarMargins.swift`) and 6 points between items (`BarMargins.gap`, `BarMargins.swift`). The default classic background is black.
- The right end holds the pin (38 points, 2 grid units), then the 6 point gap, then the group switch (148 points, 7 grid units) (`ItemDefaults.swift`; `AppViewFit.swift`). The block is 192 points. No rule shortens or drops it. The pin sits to the left of the switch.
- The switch appears only when the bar has more than one view (`BarContentController.swift`). The pin appears only when the switch does (`BarContentController.swift`). The switch keeps index `items.count` and the pin takes `items.count + 1` (`BarLayerView.swift`).
- When the row is too wide, flexible items shrink first, and then items are dropped from the end, one at a time. The group switch is never dropped. The dropped count is shown in the menu (`LayoutEngine.swift`).
- A view whose items still do not fit in a compact row is split into pages, and each page ends with a More item (`AppViewFit.swift`).

## Groups, views and app presets

- `MainView.resolve` returns `mainView` when the file has that group, else the first group, else Function Keys (`MainView.swift`).
- For the app in front, the saved choice wins (`MainView.swift`). Without one, `normalView` applies: the app view when `appViewsTakeOver` is true and the app has a preset, otherwise the main view (`MainView.swift`). The front app is resolved in `MainView.swift`.
- Default Group choices (`DefaultGroupWriter.swift`): App Group sets `appViewsTakeOver` to true, clears `secondaryGroup`, and sets `mainView` to the Secondary Group. One group sets `mainView` to that group and `appViewsTakeOver` to false, and keeps the Secondary Group in `secondaryGroup`.
- A choice equal to the normal view is not kept as a separate choice (`AppChoiceRule.swift`).
- The pin (`BarContentController.swift`) writes an `appMainViews` entry for the app in front, through the config owner. It never changes `mainView` or `secondaryGroup`. Every app has a pin, including apps with no preset. A filled pin does nothing, since the view on screen is already the main view. A pin with no app known is disabled, and the pin is inert while the bar is edited (`BarContentController.swift`).
- Built-in groups (`PrebuiltGroups.swift`): `PrebuiltGroups.all` is `[functionKeys, mediaKeys]`.
  - Function Keys (`function-keys`): Esc, a keystroke with key code 53, then F1 to F12.
  - Media Keys (`media-keys`): previous and next (`mediaKey`), play and pause, a volume slider (`outputVolume`), a mute toggle (`outputMute`), a keep-awake toggle (`keep-awake`, `keepDisplayAwake`), and two `openURL` buttons: Safari (title "Safari") and Calculator (title "Calc") (`PrebuiltGroups.swift`).
- App presets (`AppPresets.swift`): Chrome (`com.google.Chrome`), Safari (`com.apple.Safari`), Herdr (`dev.herdr.app`) and Rex (`com.superlogical.rex`). The typing buttons (Approve, Disapprove and Elaborate in Herdr and Rex) use `typeText` (`AppPresets.swift`). Typing buttons never press Return (`AppPresets.swift`).
- `PressGuard` (`PressGuard.swift`): a button made for one app acts only while that app is frontmost. A press that types text is refused when Touchbara itself, or an unnamed process, is frontmost.
- No custom-button screen exists. `ButtonDraft(` is not constructed anywhere in Sources, and the builder's web-address check (`ButtonWebAddress.swift`) is unreachable from the UI. The picture write path is unreachable as well (see Privacy).

## Edit Bar

- The menu item **Edit Bar** starts edit mode (`EditMenuSection.swift`). While editing, the same item reads **Save** and saves (`EditMenuSection.swift`).
- Start rule (`EditStartRule.swift`): the item is enabled when the settings file can be used, Edit Bar is not already on, and no full-screen window covers the bar. The third argument is the bar's hidden state, passed in as `fullScreenCovered` (`AppCoordinator.swift`). So a closed lid or a mirrored built-in display also stops the start. Unsaved Functions changes disable it too (`AppCoordinator.swift`; `SessionLock.swift`), and the menu then shows "Finish or revert the changes in Settings first." (`SessionLock.swift`).
- A session holds a draft in memory, and nothing is written until it is saved (`EditSession.swift`).
- The popup (`EditPopupView.swift`) has these buttons: Reset Group (Clear Group for a group you made, `GroupControls.swift`), Cancel, and Save, which is the header button and the default button. The question adds Save, Discard and Keep Editing. It offers the items of the other groups, the unused items and the built-in items (`EditInventory.swift`), and the three spacers (`SpacerVariant.swift`).
- A removed item goes to `unused` unless it is a spacer or a built-in item (`EditRules.swift`).
- Each placed item gets a unique id (`EditSession.swift`). Spacers use the ids `spacer`, `spacer-wide` and `spacer-extra-wide` (`SpacerVariant.swift`).
- Esc and Cancel (`EditEscapeRule.swift`): with no changes, Esc leaves at once. With changes, the first Esc asks the question with Save, Discard and Keep Editing, and a second Esc closes the question.
- Save (the popup button, Return, and the menu item) calls `saveAndLeave(stayOnFailure: true)`. A failed save keeps edit mode open, with the reason in the popup (`EditModeController.swift`).
- Hiding the bar (a full-screen window, a closed lid, a mirrored built-in display) keeps the draft and edit mode. A drag or resize in progress is cancelled, the popup and the group tabs are ordered out, and nothing is saved. When the bar returns, the popup and the tabs come back at the bar, and the popup does not take the keyboard. While the bar is hidden, the menu's **Save** saves and ends edit mode (`EditMenuSection.swift`), and a failed save or a draft file shows in the menu's "Edit:" line.
- Quit asks about a bar that holds changes. Edit Bar open with no changes leaves edit mode and quits without a question, and a quit with nothing pending just quits. A signal (SIGINT, SIGTERM, SIGHUP) cannot ask, so it saves the drafts as before, also while an alert is open: the alert closes first. After an answered quit, nothing is written a second time. A save that failed keeps the draft, and a save that went to `config.draft.json` has already written it: either way the app stays running. A sheet in Settings: the button builder with changed fields, or a leave question, cancels a menu quit and brings Settings to the front with its sheet. A harmless sheet does not block the quit. For logout, restart and shut down, a sheet never cancels it.
- Guides are 1 point lines every 22 points from the 14 point inset, white at 10 percent (`BarTheme.swift`). Items slide to make room while another is dragged (`BarTheme.swift`).
- Group tabs show from two groups (`EditGroupTabsPanel.swift`). Each tab is 22 points high (`GroupTabs.swift`). A tab takes a mouse click (`EditGroupTabsPanel.swift`).
- The remove mark is drawn at `EditItemOverlay.swift`. Spacers have a dashed outline (`EditItemOverlay.swift`).
- While Edit Bar is open, or fn is held, a press on the bar counts for nothing (`BarContentController.swift`).

## Settings tabs

- The Settings window is a tab view with General, Appearance, Functions, Integrations and Advanced (`SettingsTabViewController.swift`). The window title follows the tab label (`SettingsTabViewController.swift`). The last tab shown is kept in UserDefaults (`SettingsTabViewController.swift`).
- The menu item reads "Settings…" with the key comma (`SettingsTab.swift`).

### Functions

- `FunctionsRow` (`FunctionsListModel.swift`) carries `isPinned`, which marks the group switch row with the detail "Always last", and `isDimmed`, which marks a Displayed row that the bar drops at this width, with the detail "Not shown: bar full" (`FunctionsListModel.swift`).
- The pinned row cannot be dragged (`FunctionsListPane.swift`). Rows drag with the pasteboard type `com.touchbara.functions-row` (`FunctionsListPane.swift`).
- The Hidden list is under the headings Spacers, Keyboard, Custom and Apps (`HiddenSection.swift`). An entry's heading follows what it does: item kinds and actions are mapped in `HiddenSection.swift`.
- Keys (`FunctionsKeyRule.swift`; `FunctionsSettingsViewController.swift`; `FunctionsListPane.swift`): Command with Delete, Forward Delete or Right Arrow hides the selected Displayed row. Command with Option and Up or Down moves it. Bare Return or keypad Enter in Hidden shows it. A double-click runs the row's action.
- The right-click menu has Hide, Move Up, Move Down and Show (`FunctionsSettingsViewController+Actions.swift`).
- Buttons: "Hide →" and "← Show" (`FunctionsTabControls.swift`), "Reset Group" (`FunctionsTabControls.swift`), "Revert" and "Save" (`FunctionsTabControls.swift`), and icon-only up and down buttons (`FunctionsTabControls.swift`).
- The group footer (`FunctionsGroupFooter.swift`) has an Add Group button and a Remove Group button, and a Group Actions menu with Rename and Change Icon. Removing a group asks in a sheet with Cancel (the default) and Remove (`FunctionsSettingsViewController+Groups.swift`).
- Width (`FunctionsWidthControls.swift`): a stepper that also takes the bare up and down arrow keys (`WidthStepper`), a value such as "4 units (82 pt)", and an Auto button, enabled only while the item has its own width.
- Rename (`GroupNameEditor`): Return commits the name, and Esc puts the old name back (`GroupNameEditor.swift`).
- Save writes the draft through `FunctionsDraft.save` (`FunctionsDraft.swift`) and makes `config.json.bak` (`FunctionsDraft.swift`).
- Leave questions: "Save changes to the bar?" with Save, Discard and Keep Editing (`FunctionsLeaveSheet.swift`).

### Appearance

- The tab edits a draft. The bar takes a change only on Apply (`AppearanceSettingsViewController.swift`). Revert and Apply are enabled only when the draft can be applied or reverted (`AppearanceSettingsViewController.swift`).
- Restore Defaults fills the draft only (`AppearanceSettingsViewController.swift`).
- When the config cannot be used, every Appearance control is disabled, and the tab shows the reason with an Open Config Folder button (`AppearanceSettingsViewController.swift`; `AppearanceSettingsViewController+Layout.swift`).
- The preview is the real bar ground, `BarGroundView`, in a non-interactive strip (`AppearancePreviewView.swift`).
- The classic colour is an `NSColorWell` with alpha always 1 (`AppearanceColor.swift`). The opacity range is 0.3 to 1 (`Appearance.swift`).
- The Show labels caption reads "Off: items with an icon show only the icon." (`AppearanceSettingsViewController+Layout.swift`). A title is hidden only when the item has a known icon and labels are off (`AppearanceRules.swift`; `BarItemLabel.swift`). A hidden name is set as the tooltip and accessibility label (`BarItemLabel.swift`). The group switch follows the same rule (`GroupSwitchLook.swift`). Esc and F1 to F12 have no icon, so they keep their titles.
- The Liquid Glass footnote reads "Follows the Liquid Glass setting in macOS System Settings, Appearance." (`AppearanceSettingsViewController+Layout.swift`). This is app wording, and it was not checked on a Mac.
- Leave question: "Apply the appearance changes?" with Apply, Discard and Keep Editing (`SettingsTabViewController+Leaving.swift`).

### General

- The header shows the app name and version (`GeneralSettingsSection.swift`).
- The Dock row sits between Mini screen and Updates, labelled Dock (`GeneralSettingsSection.swift`; `DockWords.swift`). Its button is Change Dock. Its caption reads "Hides the Dock at the bottom of the screen. The Dock restarts, so it blinks briefly." while the Dock is not set, and "The Dock is hidden at the bottom." beside a green check once it is (`DockSetupSettingsSection.swift`; `DockRowState.swift`). The row reads the Dock when the tab appears and once a second while the Settings window is on screen. After a change that did not take, the button is enabled again, and its next press retries the change even when the Dock reads as set.
- The Bar block caption reads "A group you open from the bar goes back to the Default Group." (`BarSettingsSection.swift`). The timer pop-up's accessibility label is "Go back, timer" (`BarSettingsSection.swift`).
- The apps list marks an app that is not installed with "(not installed)" (`AppChoicesList.swift`).
- Updates (`UpdatesSettingsSection.swift`; `UpdateRules.swift` holds the words): the row has the button "Check for Updates…" and, in a release build, the box "Enable Automatic Check". The box is on by default and writes at once, with no Apply. The button is enabled while the updater can check, as the updater reports it (`observeCanCheck`). A source build starts no updater: its button stays dimmed, and the caption "This copy was built from source and does not update itself." takes the box's place (`UpdateController.swift`). The status menu shows "Update Available…" while a found update is in the session (`UpdateMenuSection.swift`). The status menu's "Update Available…" row starts with the warning sign from `MenuWarning.swift`, as the permission rows do.
- About (`AboutContent.swift`): the licence line "AGPL-3.0-only licence. © Touchbara contributors." and the warranty line "Provided as is, without warranty of any kind." The "Source Code on GitHub" button opens the project page (`AboutContent.swift`). "Buy Felix a coffee" opens `https://buymeacoffee.com/touchbara` (`AboutContent.swift`). The coffee button uses the `cup.and.saucer.fill` symbol (`GeneralSettingsSection.swift`).
- Links open with `NSWorkspace.shared.open` (`GeneralSettingsSection.swift`).
- View Licence opens the bundled `LICENSE` (`LicenceSheet.swift`).

### Integrations

- The tab is empty (`IntegrationsSettingsViewController.swift`).

## Privacy: what is read, written and logged

Reads:

- The settings file (`ConfigStore.swift`; `DiskConfigFiles.swift`), and the state files `reservation.json` and `touchbar-status.json` (`JSONFileStore.swift`).
- The window list, for these fields only: owner process id, layer, bounds, owner name and alpha (`WindowListReader.swift`). Window names are not read.
- The focused window's attributes: `AXFocusedWindow`, `AXPosition`, `AXSize`, `AXSubrole` and `AXFullScreen` (`FocusedWindowAccessor.swift`). `AXTitle` and `AXValue` are not read.
- The fn key state, polled every 0.1 seconds (`FnKeyReader.swift`; `FnKeyWatcher.swift`). It counts only when Accessibility is trusted (`FnKeyWatcher.swift`).
- While the group picker is open, a global key monitor sees key presses. It acts only on Esc, and the monitor is removed when the picker closes (`BarGroupPickerPanel.swift`). Any mouse press ends the picker. Whether macOS asks for Input Monitoring for this monitor has not been checked on a Mac. This is an open question.
- App names and icons, through `NSWorkspace.urlForApplication(withBundleIdentifier:)` for an app's bundle id (`AppCoordinator.swift`; `ButtonItemFactory.swift`; `AppChoicesList.swift`). `InstalledAppScanner` lists the apps in `/Applications`, `~/Applications` and `/System/Applications` by the folder rule of the Hidden list. For each listed bundle it reads `Contents/Info.plist` for the bundle id and the background-only flag (`InstalledAppScanner.swift`). The Hidden list calls the scanner through `InstalledAppReader`, off the main thread, when the Functions tab comes on screen and when the Settings window becomes key while that tab shows, so the Applications folders are scanned.
- The bundled `LICENSE` (`LicenceSheet.swift`), and pictures in the images folder (`PictureLoader`).
- The notification authorisation status (`NotificationPoster.swift`, which `ConfigNotifier.swift` and `UpdateNotifier.swift` both use).
- The updater, in release builds (read from the code and Sparkle 2.11.1's source; not checked on a Mac): the appcast at the feed address (see Network). Sparkle reads `SUFeedURL`, `SUEnableAutomaticChecks`, `SUScheduledCheckInterval`, `SUAutomaticallyUpdate` and `SUSendProfileInfo` from the app's defaults first, then from `Info.plist` (`SUHost.m`; `SPUUpdater.m`; `SPUUpdaterSettings.m`). It reads `SUPublicEDKey`, `SURequireSignedFeed`, `SUVerifyUpdateBeforeExtraction`, `SUAllowsKeyRotationBeforeExtraction`, `SUSignedFeedFailureExpirationInterval` and `SUAllowsAutomaticUpdates` from `Info.plist` only, so a defaults write cannot change them (`SUHost.m`; `AppInstaller.m`; `SUAppcastDriver.m`; `SPUUpdaterSettings.m`). The release build writes `SUFeedURL`, `SUPublicEDKey`, `SUEnableAutomaticChecks`, `SUAllowsAutomaticUpdates`, `SUVerifyUpdateBeforeExtraction`, `SURequireSignedFeed`, `SUAllowsKeyRotationBeforeExtraction` and `SUSignedFeedFailureExpirationInterval` into `Info.plist` (`scripts/release_lib.sh`). The app does not write `SUScheduledCheckInterval`, `SUAutomaticallyUpdate` or `SUSendProfileInfo` (`SPUUpdaterSettings.m`). The app reads the defaults key `updateTestFeed`, which is used only when it is an https address of one tagged release's appcast in this repository on github.com (`UpdateController.swift`; `UpdateRules.swift`).
- The Dock's two settings, `orientation` and `autohide`, in the `com.apple.dock` preferences domain (`DockPreferences.swift`; `DockChanger.swift`). They are read at launch for the Dock offer, when the General tab appears, and once a second while the Settings window is on screen (`DockSetupSettingsSection.swift`). A Dock change reads them while it waits for the Dock to run with both settings. The Dock process is looked up by its bundle identifier (`NSRunningApplication`, `DockChanger.swift`).
- Not read: the clipboard (there is no `NSPasteboard.general` use; pasteboards carry only drags, `EditDrag.swift`). Herdr and Rex files, transcripts and conversations: those apps appear only as preset definitions. Screen contents: no screen capture in reachable code.

Writes:

- `config.json`, written atomically. `config.json.bak` is written before a save replaces the file (`EditSave.swift`; `FunctionsDraft.swift`). `config.draft.json` (then `config.draft-2.json`, up to 99) is written when the file changed meanwhile (`ConfigStore.swift`). `config.v1.json.bak` (then `config.v1-2.json.bak`, up to `config.v1-99.json.bak`) is written when an old-format file is set aside (`ConfigSetAside.swift`).
- `reservation.json` (`AppSupportPaths.swift`), `touchbar-status.json` (`AppSupportPaths.swift`; only the unreachable mirror writes it), and `touchbara.lock` (`AppSupportPaths.swift`).
- Pictures in the images folder, only from `pendingPictures` (`FunctionsDraft+Buttons.swift`). No screen picks a picture file, so this write path is not reachable from the UI.
- The Dock's `autohide` (true) and `orientation` (`bottom`) in the `com.apple.dock` preferences domain, only when a Dock change runs, from Change Dock in the launch offer or in Settings (`DockChanger.swift`). A retry after a change that did not take writes them again. Then the Dock restarts with `/usr/bin/killall Dock`. If the save fails, the Dock is not restarted, and this process puts back the values it read before the write (`DockChanger.swift`).
- UserDefaults: `windowNudgerEnabled` (`NudgerPreference.swift`) and the last Settings tab (`SettingsTabViewController.swift`).
- UserDefaults: `dockPromptSuppressed` (`DockSetup.swift`), set to true when Don't remind me is ticked, whichever button closes the Dock offer (`DockPrompt.swift`).
- UserDefaults: `updateNotifiedVersions` (`UpdateNotice.swift`), the versions whose update notice was posted, so a relaunch does not post it again (`UpdateNotifier.swift`).
- UserDefaults that Sparkle writes in release builds (read from Sparkle 2.11.1's source; not checked on a Mac):
  - `SUEnableAutomaticChecks`, when Enable Automatic Check changes (`SPUUpdaterSettings.m`).
  - `SULastCheckTime`, each time a check starts or ends (`SPUUpdater.m`).
  - `SUHasLaunchedBefore`, once, when the updater first starts (`SPUUpdater.m`).
  - `SUFeedURL`, removed at each release launch, so that a stored address cannot replace the release feed (`UpdateController.swift`; `SPUUpdater.m`).
  - `SUSkippedVersion`, `SUSkippedMajorVersion` and `SUSkippedMajorSubreleaseVersion`, when the user chooses Skip This Version (`SPUUIBasedUpdateDriver.m`; `SPUSkippedUpdate.m`).
  - `SUUpdateGroupIdentifier`, a random number that Sparkle creates on the first background check (`SUAppcastDriver.m`; `SUPhasedUpdateGroupInfo.m`).
- The downloaded update, in the user's Caches folder under `dev.touchbara.app/org.sparkle-project.Sparkle`, in `PersistentDownloads` (`SPUDownloader.m`; `SPULocalCacheDirectory.m`). The download starts only after the user chooses Install (`SPUUIBasedUpdateDriver.m`). The installer then uses an `Installation` folder in the same place (`AppInstaller.m`), and installs the new app in place of the running one (`SUInstaller.m`). Not checked on a Mac.
- Notifications (`NotificationPoster.swift`): Touchbara asks macOS for permission to show notifications when it first posts a notice and the permission is not yet answered. It posts a notice only when notifications are allowed. The update notice, which names the new version, is posted at most once per version. It leaves Notification Center once the user acts on the update or the update session ends (`UpdateNotifier.swift`; `UpdateController.swift`). A click on it checks for updates when the updater can, and otherwise keeps the click until the updater can (`UpdateClickGate.swift`).
- There is no login item. The app's own code has no `SMAppService`, `LSSharedFileList`, LaunchAgent or `launchctl` use. When an update is installed, Sparkle's installer submits a launchd job for its progress tool with `SMJobSubmit`, which Sparkle's comment calls a non-permanent helper. That job is not a login item (`SUInstallerLauncher.m`; not checked on a Mac).

Trash: `PictureStore.sweep` (`PictureStore.swift`) moves unused regular files with Touchbara names in the images folder to the Trash, through `FileTrashing`. It runs from `FunctionsDraft.save` (`FunctionsDraft.swift`; `FunctionsDraft+Buttons.swift`). A picture file you placed by hand with a Touchbara name can be moved there.

Network: the app makes no network request of its own. Its only network use is the updater: Sparkle 2.11.1, pinned exactly in `Package.swift` and used by the `Touchbara` target only. A source build starts no updater and makes no update request. The points below are for release builds (see [Version and release inputs](#version-and-release-inputs)).

- Checks: with Enable Automatic Check on, the app checks at each launch, and Sparkle checks about once a day while the app runs. Sparkle's default interval is one day, and the app does not set `SUScheduledCheckInterval` (`UpdateController.swift`; `SPUUpdater.m`; `SPUUpdaterSettings.m`). Check for Updates… checks when chosen. Each check fetches the appcast at the feed address.
- Feed: `SUFeedURL` in `Info.plist` is the release feed. `scripts/build_app.sh` writes it from `TOUCHBARA_FEED_URL` when it stamps a release build (`scripts/release_lib.sh`). The defaults key `updateTestFeed` can replace it with a pre-release appcast, but the app takes that address only when it is an https address of one tagged release's appcast in this repository on github.com (`UpdateRules.swift`; `UpdateController.swift`).
- Download: the disk image is downloaded only after the user chooses Install in Sparkle's update window (`SPUUIBasedUpdateDriver.m`). Automatic download is off, because release builds set `SUAllowsAutomaticUpdates` to NO (`scripts/release_lib.sh`; `SPUUpdaterSettings.m`).
- Release notes: `scripts/release.sh` embeds them in the appcast (`--embed-release-notes`), so the update window makes no second request for them (`generate_appcast/ArchiveItem.swift`; `SPUUIBasedUpdateDriver.m`).
- Profile: no system profile is sent. `SUSendProfileInfo` is not set, and Sparkle reads a missing key as off (`SPUUpdaterSettings.m`). Each request names the app and its version in an HTTP header (`SPUDownloadDriver.m`).
- Signatures: the appcast must carry an EdDSA feed signature that the key in `SUPublicEDKey` verifies, because `SURequireSignedFeed` is YES, and `SUSignedFeedFailureExpirationInterval` is 0, so a feed whose signature fails is never accepted later (`SUAppcastDriver.m`). The disk image must match the `sparkle:edSignature` in the appcast's enclosure before it is unpacked, because `SUVerifyUpdateBeforeExtraction` is YES (`SUUpdateValidator.m`; `AppInstaller.m`). If that check fails, the disk image is refused, even when its Developer ID signature matches the team of the running app. The release build sets `SUAllowsKeyRotationBeforeExtraction` to NO, which turns that fallback off (`SUHost.m`; `AppInstaller.m`; `SUUpdateValidator.m`). Sparkle reads a missing key as allowing the fallback, so the setting must be written into every release build. Once the new app is unpacked, Sparkle checks its code signature when the update is code-signed (`SUUpdateValidator.m`). Changing the update key later means copies installed before the change cannot take updates signed with the new key, so each one needs a manual reinstall of `Touchbara.dmg`.
- Turning automatic checks off: clear Enable Automatic Check in Settings > General. The box writes `SUEnableAutomaticChecks` to the app's defaults (`SPUUpdaterSettings.m`). With it off, nothing checks at launch or on the daily timer (`UpdateController.swift`; `SPUUpdater.m`). Check for Updates… still checks when chosen. A developer can set the same key with `defaults write dev.touchbara.app SUEnableAutomaticChecks -bool NO`, because Sparkle reads the defaults before `Info.plist` (`SUHost.m`).

Other URL literals: the app's own code (`Sources`, `Tests`) has no `URLSession`, `NWConnection`, `NWListener`, CFNetwork, `URLRequest`, `dataTask`, `getaddrinfo` or socket use. The URL literals in the code are the About links (`AboutContent.swift`), the prebuilt file URLs (`PrebuiltGroups.swift`), and the `https://` prefix that `ButtonWebAddress.swift` adds to a website address typed without a scheme. That builder is reached from the Functions tab's New and Edit buttons, in the Open Website type of the button sheet (`FunctionsSettingsViewController.swift`; `ButtonDraft.swift`). Links open in the browser with `NSWorkspace.shared.open` (`SystemActionBridge.swift`; `GeneralSettingsSection.swift`).

Scripts: `scripts/release.sh` contacts GitHub (`git fetch --tags origin`, from the public clone), Apple's notary service (`xcrun notarytool submit --wait` for the app and for the disk image, and `notarytool log` after a refusal), and Apple's timestamp server (`codesign --timestamp` on the disk image). `xcrun stapler staple` retrieves the notarization ticket. It uploads nothing, and Sparkle's `generate_appcast`, which it runs, makes no request. `scripts/build_app.sh` contacts Apple's timestamp server when it signs a release build. `scripts/check.sh` and `scripts/build_app.sh` run `swift build`, which downloads Sparkle the first time. `scripts/release_lib.sh` contacts nothing: it defines functions and reads files with `plutil`, `awk` and `git`. `scripts/test_release_lib.sh` runs with fake signing, notary and git tools and with no network tool on its path.

Analytics: no analytics, telemetry or crash-reporting SDK appears in Sources, `Package.swift` or the scripts.

Logs: the subsystem is `dev.touchbara.app` and the category is `app` (`Log.swift`). There is no log file. Sparkle's own messages go to the system log under the subsystem `org.sparkle-project.Sparkle` and the category `Sparkle`, with public text (`SULog.m`; not checked on a Mac). The app logs at `BarContentController.swift`, `ConfigService.swift` and `EditModeController.swift` (public). `ActionDispatcher.swift` logs "Action failed:" with the error text, without `privacy: .public`, so macOS keeps that text private by default (not checked on a Mac). For a link, `SystemActionBridge.swift` puts the address into that text. Refusals (`ActionDispatcher.swift`) carry no names or text. The Dock change logs in the category `dock` (`DockChanger.swift`): its failure reason, and, when the Dock is not set in time, the two settings and whether the Dock is running. The Desktop & Dock link of the failure alert logs in the category `app` when it does not open (`DockPrompt.swift`).

## Private macOS interfaces and the mirror

- The private interfaces are loaded by name with `dlopen` and `dlsym` (`PrivateFramework.swift`). A missing framework or symbol gives nil. The feature turns off with a message, and the app does not crash.
- SkyLight gives the Dock rect, through `DockRectBridge`. DFRFoundation gives the Touch Bar status and picture, and touch input. Only the unreachable mirror uses the last two.
- `CGDisplayStreamStart` and `CGDisplayStreamStop` are used only by `TouchBarFrameStream`, which only the unreachable mirror reaches. The SDK headers mark them deprecated from macOS 14 and obsolete from macOS 15, in favour of ScreenCaptureKit. A later macOS may remove them.
- Each mirror session leaves one stream object allocated (`TouchBarFrameStream.swift`). Whether it may be released was not confirmed on a Mac.
- Liquid Glass: the bar panel answers the private `NSWindow` query `_hasActiveAppearanceIgnoringKeyFocus` (`BarGround.swift`; `BarPanel.swift`). `GlassMode.resolve(style:selectorAvailable:)` (`GlassMode.swift`) picks the look: a classic bar is `classic`, and a glass bar is `glass` when the selector is available and `flatTint` when it is not. If the selector is missing, the bar logs "Liquid Glass is not offered on the bar: NSWindow has no <selector> selector on macOS <version>, so the bar shows a flat tinted fill" (`BarGround.swift`). The query was verified on macOS 27.2.1 only.
- `SystemActionBridge.perform` (`SystemActionBridge.swift`) and the setting switch in `SystemSettingsBridge.swift` have no default case, so the compiler asks for each new case.

### Mirror and the App Touch Bar (unreachable)

- `MirrorService.enter()` (`MirrorService.swift`) has no caller, so the mirror cannot start.
- `MirrorController.leave` (`MirrorController.swift`) does nothing without a saved record in `touchbar-status.json`. So quitting does not restore a system Touch Bar status.
- `BarMode.appTouchBar` (`BarMode.swift`), the mirror, the touch forwarding and the frame stream remain in the code, but nothing reaches them.
- The App Touch Bar was removed from the menu because macOS 27 blocks its mirror with error 1000.

## Dock, full screen, displays and the window nudger

- The reservation (`ReservationService.swift`; `ReservationPlanner.swift`) keeps the bar's row reserved in the Dock's rect. Its reason is kept for the menu. Quitting restores the Dock through `ReservationService.restoreOnQuit` (`ReservationService.swift`; `AppCoordinator.swift`).
- The reserved row is the bar's real height: the `bar` `height` setting times the bar scale, rounded to whole points on a scaled bar (`AppCoordinator.tickReservation`; `ReservationService.tick(barDisplay:barHeight:)`). A new height rebuilds the row from its saved original, so a second row never stacks (`ReservationPlanner.planForOwnRow`). While auto-hide is off, a row that the Dock has rewritten at another width is rebuilt at the Dock's current width and the new height (`ReservationPlanner.planForRewrittenRow`).
- Auto-hide: the Dock's auto-hide strip is used only when auto-hide is on, the Dock is at the bottom edge, and the Dock is on the bar's display. The code calls that last test `isOnMainScreen` (`ReservationPlanner.swift`; set at `DockEnvironmentReader.swift`).
- Displays: the bar and the nudger use the built-in display, even when an external display holds the menu bar (`BuiltInDisplayRule.swift`; `ActiveDisplayReader.swift`: `CGDisplayIsBuiltin`, `CGDisplayIsInMirrorSet` and `CGDisplayIsMain`). The bar hides when there is no bar display, or when a full-screen window covers it (`BarHiddenRule.swift`).
- Bar scale: a built-in display narrower than 1512 points draws the bar smaller. The factor is the display's width over 1512, capped at 1 (`BarScale.swift`). The bar is designed for 1512 points, and its layout works in drawn-bar points, the real size over the factor. On a scaled bar one drawn-bar point is the factor in screen points: on a 1147 point display that factor is about 0.76. `BarScaleView` (`Sources/Touchbara/BarScaleView.swift`) holds the bar's layer at that size, so the buttons, text, symbols, height, popups, group picker and tooltip shrink together. A display 1512 points or wider draws the bar at full size. `AppCoordinator.tickReservation` runs about every 0.2 seconds and on a display change, and it sets the factor. A new factor or a changed row rebuilds the bar, which closes the group picker and hides the tooltip; an unchanged bar at the same factor leaves both.
- Temporary test setting (TEMP-SCALE): `defaults write dev.touchbara.app barScaleTest -float 0.75` (or `0.85`) caps the factor at that value, so the bar is drawn at it on a wide display. Any other value is ignored, and a test value can only make the bar smaller. The value is read once at launch, so quit and reopen Touchbara after each change. Turn it off with `defaults delete dev.touchbara.app barScaleTest`, then quit and reopen. To remove the setting from the code, search for `TEMP-SCALE`: delete the `testScale` property and its read in `AppCoordinator`, the `testValue` parameter of `BarScale.choose` and each call of it (in the tests too), `testFactors` and `forcedFactor` in `BarScale.swift`, and the cases marked TEMP-SCALE in `BarScaleTests`.
- Full screen (`Sources/TouchbaraCore/Visibility/FullScreenDecision.swift`; `FullScreenRule.swift`): the state is refreshed at launch (`AppCoordinator.swift`) and every 0.5 seconds by `RepeatingTimer`. A layer 0 window of another process that spans the display from its top edge to its bottom edge counts. A browser in true full screen can start below the top edge, so the menu bar's own window (owned by MenuBarAgent, layer 25) and another app's window spanning the screen below it also count. This layer 25 signal was measured on macOS 27.2. The focused window's `AXFullScreen` flag counts only with Accessibility, and only on the bar's display (`FocusedWindowFlagRule.swift`).
- Window nudger: `WindowNudger.swift` decides which windows to shorten. A window whose size is the size it last settled at, and whose bar has not risen since then, was only moved, so `isResized` (`WindowNudger.swift`) and `barRose` (`WindowNudger.swift`) leave it alone. The bar has risen when its top edge is more than 0.5 point higher than at the window's last settled pass (`barTopTolerance`, `WindowNudger.swift`). `noteSettled` (`WindowNudger.swift`) and `recordResult` (`WindowNudger.swift`) keep each window's settled size and bar in `WindowNudger.settled`, keyed by window id and tagged with the id of the process that owns the window. Nothing caps the number of windows kept, so a window's record lasts until its app quits. When `didTerminateApplicationNotification` names an app, `observeNudgerAppQuits` (`AppCoordinator.swift`) passes its process id on through `WindowNudgeService.forgetApp` (`WindowNudgeService.swift`), and `forget(processID:)` (`WindowNudger.swift`) drops that app's sizes, bars and refusals. `WindowNudgeService.swift` runs a pass every 0.5 seconds while the nudger is on. It reads the mouse buttons before and after the window read (`WindowNudgeService.swift`) and notes a settled size and bar when it does not shorten. It reads the focused window through AX, sets its height with `AXSize` (`FocusedWindowAccessor.swift`), and records the result with the bar.
- The menu row "Window Nudger" is in `ToolsMenuSection.swift` with a checkmark, and it is toggled at `AppCoordinator.swift`. `NudgerPreference` stores `windowNudgerEnabled` in UserDefaults (`NudgerPreference.swift`). It is on by default, registered at `AppCoordinator.swift`.
- The Dock setup (`DockSetup.swift`; `DockPrompt.swift`; `DockChanger.swift`). The launch offer is decided by `DockSetup.shouldPrompt`. It shows when the two Dock settings are not both on, whatever display the Dock is on, when "Don't remind me" is not set, when the bar is on screen, and when the launch did not show the old-config question. It waits while another modal window of Touchbara is open, and it looks again every half second. A click reads the Dock again, so a Dock that is already set is left alone. A change polls every quarter second, for up to 5 seconds after the restart, until the Dock runs with both settings.

## Extending Touchbara

The code has three layers: `Sources/TouchbaraCore` (pure model, config and layout, tested), `Sources/TouchbaraSystem` (the bridges to macOS), and `Sources/Touchbara` (the app and the views).

**New action** (for example, a new kind of shortcut):

1. Add the case to `BarAction` (`Sources/TouchbaraCore/Model/BarAction.swift`) and its JSON form in `BarAction+Coding.swift`. Add a Core test.
2. Perform it in `SystemActionBridge.perform` (`Sources/TouchbaraSystem/SystemActionBridge.swift`). That switch has no default, so the compiler asks for the new case.
3. An action that changes app state, as `switchGroup` does, is handled in `Sources/Touchbara/ActionDispatcher.swift`. The bridge then needs a case that refuses it, as `switchGroup` has (`SystemActionBridge.swift`).
4. Give the action its heading in `Sources/TouchbaraCore/Edit/HiddenSection.swift` (actions are mapped there).

**New item kind** (for example, a label):

1. Add the case to `ItemKind` (`Sources/TouchbaraCore/Model/ItemKind.swift`) and its type word in `BarItem+Coding.swift` (the type words are all in that file).
2. Write a factory in `Sources/Touchbara` that conforms to `BarItemViewFactory`, one file per kind.
3. Add the case to `BarItemViewFactories.factory(for:)` in `Sources/Touchbara/BarItemViewFactory.swift`. That switch has no default, so the compiler asks for the new case.
4. Give the kind its heading in `HiddenSection.swift` (kinds are mapped there).

**New setting** (for example, screen brightness):

1. Add the case to `SettingID` (`Sources/TouchbaraCore/Model/SettingID.swift`) with its kind: `flag` for a toggle, `level` for a slider.
2. Read and write it in `Sources/TouchbaraSystem/SystemSettingsBridge.swift`. Its switches have no default, so the compiler asks for each one.
3. No factory change is needed. A `toggle` needs a flag setting, and a `slider` needs a level setting.

The steps for adding a native layer were removed, because layers became groups (the group list is in `Sources/TouchbaraCore/Config/ConfigDocument.swift`).

## Tests and checks

- `scripts/check.sh` is the full gate (see [Build and run](#build-and-run)).
- Unit tests live in `Tests/TouchbaraCoreTests` (the pure model, config and layout) and `Tests/TouchbaraSystemTests` (the bridges and system code).
- No test reads the README, so the README can change without test changes.

## Known limits (developer detail)

The user-facing limits are in [README.md](README.md#known-limitations). Developer detail:

- Private interfaces can break after a macOS update. Their lookups happen by name at run time (see above).
- The bar sits above the Dock, not below it. A visible Dock cannot be moved by an app, so the row is drawn directly above it. With an auto-hidden Dock, the row sits at the bottom edge, and moving the pointer there still shows the Dock over the bar.
- The reservation can be off. When the Dock rect cannot be read or changed, when a refused write stops the reservation for the session, or when the reservation record cannot be read, no space is reserved. The row then sits just above the Dock and can cover the bottom of windows. The menu says why (`ReservationService.swift`).
- A damaged reservation record: until it can be read again, nothing is reserved and nothing is restored on quit. Touchbara does not delete the record.
- A forced kill (SIGKILL) or a crash skips the restore on quit. The saved record stays on disk. At the next launch, `tickReservation` loads it (`AppCoordinator.swift`; `ReservationController.tick`, `ReservationController.swift`) and carries on from it. The record is kept so that the next launch does not stack a second row (`ReservationController.swift`). A normal quit then restores the Dock.
- Launch also calls `mirror.recoverLeftover()` (`AppCoordinator.swift`). That restores a Touch Bar status from a saved record, and only the unreachable mirror writes that record, so in practice the call does nothing.
- The Touch Bar picture uses the `CGDisplayStream` calls described above. A later macOS may remove them, and the picture would then stop.
- Stream object: each mirror session leaves one stream object allocated (`TouchBarFrameStream.swift`).
- The layer 25 full-screen signal was measured on macOS 27.2. On other builds, full screen then needs the Accessibility permission.
- A Dock on another display gets no reservation, so the bar sits at the bottom edge of the built-in display, and the nudger keeps windows above it.
- Not verified on hardware: this Mac has no Touch Bar, so the virtual Touch Bar picture, touch forwarding and fn hold have not been checked by hand. The mirror that would use the first two is unreachable.
- Liquid Glass: the private query was verified on macOS 27.2.1 only. After each macOS update, choose Liquid Glass, put a bright window behind the bar, and check that the bar bends what is behind it. The query is defined on the bar panel only (`BarPanel.swift`), so the glass preview inside the Settings window is not affected (not checked on a Mac).
- Signing: without the Touchbara Dev certificate, the build is signed ad hoc, and permissions reset on each rebuild. See [After each rebuild](#after-each-rebuild).
- Hand edits need a relaunch. See [Settings file](#settings-file-version-2).
- Input Monitoring for the group picker's key monitor is an open question (see Privacy).
- A Dock restart that fails after the two settings are saved leaves them set while the Dock still runs the old ones. The Settings row then shows its not-set state with the button enabled, and its next press writes and restarts the Dock again (`DockChanger.swift`; `DockSetupSettingsSection.swift`).

## Licence

Touchbara is released under the GNU Affero General Public License, version 3 only (`AGPL-3.0-only`). The full text is in [LICENSE](LICENSE). The build copies it into the app, and View Licence in the General tab shows the notice and the full text.
