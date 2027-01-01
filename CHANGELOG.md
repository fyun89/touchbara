# Changelog

Each release has a section headed `## VERSION (build BUILD)`, with Breaking, New and Fixed entries.

## 0.2.0 (build 6)

### Breaking
- If you built Touchbara from source, macOS may ask for Accessibility again once, because the release app is signed with a different certificate.

### New
- Touchbara checks for a new version when it starts and about once a day. Turn the automatic checks off with Enable Automatic Check in Settings > General.
- Check for Updates… in Settings > General checks for a new version now.
- Update Available… appears in the menu bar menu when a new version is found.
- Touchbara.dmg: a signed and notarized disk image on the release page, so you can install without building.
- Touchbara.dmg opens to a small window with Touchbara and the Applications folder side by side, so you can drag the app across.
- When the automatic check finds a new version, Touchbara posts one notification for it. Click the notification to open the update window.
- At launch, Touchbara offers to hide the Dock at the bottom of the screen, where the bar works best. Change Dock makes the change, Not Now leaves the Dock as it is, and Don't remind me stops the offer.
- Settings > General has a Change Dock button for the same change.
- Missing permissions and Update Available… in the menu bar menu start with a warning sign.

### Fixed
- Mini screen: after a flick, the scroll stops when the mouse moves or a mouse button is pressed.
