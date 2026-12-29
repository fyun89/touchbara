# Touchbara

<img src="assets/AppIcon.svg" width="128" alt="Touchbara">

> Developers and advanced users: see [README_DEV.md](README_DEV.md) for building from source, the settings file, and how to extend Touchbara.

Touchbara shows a Touch Bar style row above the Dock on a MacBook that has no Touch Bar. The row shows one group of buttons at a time. Two groups come with the app: **Function Keys** (Esc and F1 to F12) and **Media Keys** (previous, play, next, volume, mute, keep awake, and shortcuts to Safari and Calculator). You can add, rename and remove groups in Settings. Chrome, Safari, Herdr and Rex also have buttons of their own. Herdr and Rex are native Mac apps with tabs and splits that work with AI agents. These buttons show while the app is in front when App Group is your Default Group, or when you have pinned a view for that app (see [Buttons for apps](#buttons-for-apps)).

## Requirements

- macOS 27 or later.
- A MacBook with a built-in display. The row is drawn on the built-in display.
- The Accessibility permission (see [Permissions](#permissions)).
- To build Touchbara yourself, a Swift 6.4 toolchain.

## Install and first run

Today the only way to install Touchbara is to build it from source. The steps are in [README_DEV.md](README_DEV.md#build-and-run).

Once it is built and open, Touchbara has no Dock icon. Its icon sits in the menu bar. Only one copy can run, so a second launch exits at once. Touchbara does not start at login, so open it again after a restart. On first launch it creates its settings file with the defaults.

To quit Touchbara, choose **Quit Touchbara** from the menu bar menu. A normal quit gives back the space above the Dock that the bar used.

### Permissions

Touchbara needs one permission: **Accessibility**. Grant it in System Settings, under Privacy and Security. Until it is granted, the menu bar menu lists it as missing, with an Open Settings line.

Without Accessibility, keystroke and media-key buttons, typed text, holding fn and the window nudger do not work.

No feature in this version needs **Screen Recording**. The menu may still list it as missing. You can ignore that line.

The first time Touchbara has a settings problem to report, macOS may ask whether Touchbara can show notifications. If you say no, the menu is the only place the problem shows.

## How to use it

### The bar

The bar sits above the Dock and shows one group at a time.

- Press a button to use it.
- With two or more groups, a switch sits at the right end of the bar. It shows the name of the group it will switch to. Tap it to go to that group. After the last group, it starts again at the first.
- With three or more groups, press and hold the switch for about 0.4 seconds to open the group picker, then pick a group. The picker closes when you press Esc, click outside it, or leave it alone for five seconds. It does not open while you hold fn or edit the bar.
- Hold fn to show the next group. It goes back when you let go.
- A group you open from the bar goes back to the Default Group. You choose the timer and the click rule under **Go back** in General.

### Editing the bar

Choose **Edit Bar** in the menu bar menu. The menu item then reads **Save**. Spacers show as dashed outlines while you edit.

| To | Do this |
|----|---------|
| Move an item | Drag it along the bar. The other items slide to make room. |
| Remove an item | Click the X on it. It goes back to the popup, so you can add it again. |
| Add an item | Drag it from the popup onto the bar. |
| Add a spacer | Drag a spacer from the popup. There are three: Spacer (16 points), Wide Spacer (60 points) and Extra Wide Spacer (126 points). |
| Change group | With two or more groups, a row of group tabs shows them. Click a tab. |
| Reset a group | **Reset Group** puts a built-in group back to its buttons. For a group you made, the button reads **Clear Group**. |
| Save and leave | **Save** saves your changes and leaves edit mode. **Save** in the menu does the same. |
| Leave without saving | **Esc** or **Cancel**. With no changes, it leaves at once. With changes, it asks: **Save**, **Discard** or **Keep Editing**. A second Esc closes the question. |

If the bar is hidden while you edit (a full-screen window covers it, the lid closes, or the built-in display is mirrored), edit mode stays on and your changes are kept, not saved. The popup and the group tabs come back with the bar. While the bar is hidden, **Save** in the menu saves your changes and leaves edit mode. If that save fails, the reason stays in the menu.

If you quit Touchbara with unsaved changes, it asks "Save changes to the bar?" with **Save**, **Discard** or **Keep Editing**. Appearance changes you have not applied get "Apply the appearance changes?" with **Apply**, **Discard** or **Keep Editing**. If a save does not finish, Touchbara stays open and tells you why.

Edit Bar is unavailable while the bar is hidden, while the settings file cannot be read, and while the Functions tab in Settings has unsaved changes. The menu says why in the last case.

### Settings

Choose **Settings…** in the menu bar menu, or press Command-comma. The window has five tabs.

**General** holds these settings. Each change is saved at once.

- **Bar**
  - **Default Group**: App Group, or one group. With App Group, an app that has buttons of its own shows them while it is in front, and every other app shows the **Secondary Group**. With one group, the bar stays on that group, except for apps you have pinned to another view.
  - **Secondary Group**: shown only while App Group is the Default Group.
  - **Apps with their own choice**: the apps that have a view of their own, and the group each one shows. An app that is not installed is marked "(not installed)".
  - **Go back**: the timer, which is 5, 7, 10, 30 or 60 seconds, or never. Then the click rule: "or after 1 click", "or after 2 clicks", or "on the timer only". The click rule is greyed out while the timer is never.
- **About**: the licence line and the warranty line, **View Licence**, **Buy Felix a coffee**, **Source Code on GitHub**, and **Check for Updates**, which is disabled and says Coming soon.

**Appearance** shows a preview of the bar at the top, then these settings:

- **Classic Bar**: a colour you choose, with opacity from 30 to 100 percent.
- **Liquid Glass**: the glass look, with a tint you choose or **No tint**. If macOS does not offer Liquid Glass to the bar, the bar shows a flat tinted fill instead.
- **Show labels**: when it is off, a button with an icon shows only its icon, and a button without one keeps its text. The name stays as a hover label and for VoiceOver.

Changes on this tab wait for **Apply**. **Revert** drops them. **Restore Defaults** fills in the defaults, which still need **Apply**.

**Functions** lists each group's buttons in two lists. **Displayed** shows them from left to right, as the bar shows them. **Hidden** lists the items you can add, under headings.

- **Hide and show**: drag a row, or click **Hide →** or **← Show**. Command with Delete, Forward Delete or Right Arrow hides the selected Displayed button. Return shows the selected Hidden button, and so does a double-click.
- **Move**: click the up and down buttons, or press Option-Command-Up or Option-Command-Down.
- **Width**: the stepper sets an item's width. The value beside it shows the width in units and points, for example 4 units (82 pt). **Auto** returns the item to automatic width. It is available only while the item has a width of its own.
- The group switch row stays last in Displayed, marked **Always last**. It cannot be dragged.
- Under the group list, the **Add Group** and **Remove Group** buttons add and remove groups. Removing a group asks first. **Group Actions** holds **Rename** and **Change Icon**. In a rename, Return saves the new name and Esc puts the old one back.
- **Save** writes the changes to the bar. **Revert** drops them. A Displayed button that the bar cannot fit at its current width is dimmed and marked **Not shown: bar full**.

**Integrations** is empty for now.

If you leave the Functions tab with unsaved changes, Touchbara asks "Save changes to the bar?" with **Save**, **Discard** or **Keep Editing**. If you leave Appearance with unapplied changes, it asks "Apply the appearance changes?" with **Apply**, **Discard** or **Keep Editing**. Quitting Touchbara with unsaved changes asks the same questions.

### Buttons for apps

Chrome, Safari, Herdr and Rex have buttons of their own. With App Group as your Default Group, the bar shows an app's buttons while that app is in front. In the browsers these include Back, Forward, New Tab, Reload and Bookmark. In Herdr they include Agents, Tabs, Split Right and Split Down. Rex has its own set. These buttons act only while their app is in front.

The pin sits just left of the group switch, and it appears only when the switch does. Press it to save the view on screen as the view for the app in front. From then on, the bar shows that view whenever that app is in front. A filled pin means the view on screen is already the main view, so pressing it does nothing.

Herdr and Rex also have **Approve**, **Disapprove** and **Elaborate**. Each one types its word into the app in front at once. Touchbara never presses Return for them. Read [Use with care](#use-with-care) before you press one.

### Window nudger

In the menu bar menu, **Window Nudger** is a row with a checkmark, in the Tools section. It is on by default. When it is on, Touchbara shortens the focused window of the app in front, so that the window stops above the bar instead of running under it. It does this when you resize a window into the bar, maximise it (also by double-clicking its title bar) or snap it, and when it first sees a window that already runs under the bar, such as one you have just opened. A window that you only move down under the bar keeps its size and is left alone, also after you switch to another app and back. When the bar grows upward over a window, for example when the bar gets taller, the window stops above the new top once you focus it and let go of the mouse button.

## Known limitations

- **Build from source only.** Installing means building Touchbara yourself. See [README_DEV.md](README_DEV.md).
- **No update check.** Check for Updates is disabled and says Coming soon.
- **No App Touch Bar.** The view that would show an app's own Touch Bar is not offered in this version.
- **No way to make a custom button in the app yet.** Custom buttons come only from hand edits to the settings file, which are not supported (see [Use with care](#use-with-care)).
- **Script buttons run only when you allow them.** Turn them on in Settings > Advanced. Then choose a script file in the button builder and press Add or OK, which approves that file as it is now. A script runs with your permissions and only while the file matches its approval. If the file changes after you approved it, its button does not run until you press OK again. On a newer macOS than Touchbara has been tested on, or when a script cannot start on its own, Touchbara opens it in Terminal instead. A script file with no `#!` line at its top does not run; a compiled program does.
- **Integrations is empty.**
- **Built-in display only.** The bar is drawn on the built-in display. It hides when the lid is closed or the built-in display is mirrored.
- **Full-screen windows hide the bar.** A window that covers the whole built-in display, from its top edge to its bottom edge, hides the bar within about half a second.
- **The bar sits above the Dock.** With the Dock set to hide automatically, the Dock can still appear over the bar when you move the pointer to the bottom edge.
- **Apps started while the bar is up keep the shorter screen area until they are restarted.** With the window nudger on (the default), a window that you resize into the bar, maximise, or that the bar grows up over, stops above it. A window that Touchbara first sees under the bar, for example one you have just opened, also stops above it.
- **Tapping fn can open the macOS emoji picker.** macOS does this for a tap of fn. Touchbara does not send that key.
- **Esc closes the edit popup only while it is the key window.** After you click another app, click the popup again before you press Esc.
- After a forced quit or a crash, open Touchbara again and quit it normally to give the space back.
- **The Dock space may not be reserved.** Sometimes the bar sits just above the Dock and can cover the bottom of windows. The menu says why.
- **Hand edits show after a restart.** Touchbara does not watch its settings file. A change made by hand shows after you quit and open Touchbara again.
- **The X can cover the end of narrow titles.** In edit mode, the X on a narrow item can cover the end of its title.
- **Private macOS features.** Touchbara uses parts of macOS that Apple does not document. A macOS update can change or remove them. A feature that needs a missing part turns off, with a message. If Liquid Glass is missing, the bar shows a flat tinted fill instead.

## Use with care

Custom or modified buttons, hand-edited settings files and modified builds are not supported. They can do harm.

- A keystroke or text button that you add by hand, with no app of its own, acts on whatever app is in front of you. A text button types its text into that app. Touchbara refuses to type while it is itself in front.
- Buttons made for Chrome, Safari, Herdr and Rex act only while their app is in front.
- Approve, Disapprove and Elaborate in Herdr and Rex type their word into the app in front straight away. Touchbara does not press Return for them. Read what the agent is asking before you press one.
- You are responsible for what you approve, reject or send to an AI agent. Touchbara does not read or check what an agent asks.

## At your own risk

Using Touchbara is at your own discretion. We do our best to keep it safe to use, but we give no warranty of any kind. Sections 15 and 16 of the licence (see [Licence](#licence)) say that the program comes without warranty and limit liability.

## Privacy

- **No analytics or telemetry.** Touchbara sends no usage data to anyone.
- **No conversations with AI agents are collected.** Touchbara does not read the text, conversations or files inside Herdr, Rex or other apps. It knows an app by its name and icon, and for Chrome, Safari, Herdr and Rex it also has a built-in button list. The Herdr and Rex lists include the words Approve, Disapprove and Elaborate. It notices when an app comes to the front.
- **It works offline.** The only thing Touchbara itself will go online for is updating: checking for and downloading new versions. Updating is not available yet, and you will be able to turn the check off.

Some buttons control other apps, such as a web browser, and those apps may then use the internet. So do links you press.

Touchbara keeps its settings and state files in `~/Library/Application Support/Touchbara` on your Mac. Its window nudger switch is stored in the app's macOS preferences. It writes short status messages to the macOS system log, not to a file. If opening a link fails, its web address can be part of that message.

## Contributing

Ideas and fixes are welcome. Start with an issue, not a pull request: see [CONTRIBUTING.md](CONTRIBUTING.md).

## Buy Felix a coffee

If Touchbara is useful to you, you can [buy Felix a coffee](https://buymeacoffee.com/touchbara).

## Licence

Touchbara is released under the GNU Affero General Public License, version 3 only (`AGPL-3.0-only`). Copyright © Touchbara contributors. The full text is in [LICENSE](LICENSE). View Licence in the General tab of Settings shows it too.
