import AppKit
import TouchbaraCore

/// The sheet behind "View Licence" in the General tab: the whole licence text in a scroll view that reads as text and
/// cannot be changed in it, and an OK button that ends it. It is its own type, so the size of the sheet and the words
/// in it live in one place, and so the object that opens it can hold the sheet while it shows.
///
/// The class is a plain class and not an `NSObject`, so the window of the sheet is built before the sheet is laid out
/// in it. The OK action is a method the Objective-C runtime looks up by name, so that action lives in the small
/// `OkTarget` below, which the sheet holds while it shows.
final class LicenceSheet {
    /// The size of the sheet: wide enough for the lines of the licence, and tall enough to read them with a scroller.
    static let size = NSSize(width: 520, height: 380)

    /// The space between the content of the sheet and the edge of its window, above, beside and below it.
    private static let padding: CGFloat = 16

    /// The size of the text of the licence: the standard text at the size the paragraphs of the licence read at.
    private static let textSize: CGFloat = 11

    /// The height the text never falls below. The text takes what the sheet leaves after the button and the padding,
    /// so this keeps a short licence from pressing the sheet down to the size of one line.
    private static let textMinHeight: CGFloat = 280

    /// The window of the sheet: titled, never resizable, and shown by the object that opens the sheet as a sheet on
    /// the settings window.
    let window: NSWindow

    /// The object the OK button names in its action, held here for as long as the sheet lives, because a button keeps
    /// its target only weakly.
    private let okTarget = OkTarget()

    /// Builds the sheet around the licence text of the app. The text is read-only and selectable, so it can be copied
    /// out of the sheet but never changed in it, and the OK button carries the Return key, so the sheet ends with the
    /// keyboard as it ends with the mouse.
    init() {
        window = Self.makeWindow()
        buildContent()
    }

    /// The window of the sheet on its own: titled and never resizable, at the size the sheet is built at. It is built
    /// here and not inline, so the window exists before the content of the sheet is put in it.
    private static func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.titled], backing: .buffered,
            defer: false)
        // The object that opens the sheet drops the sheet when it ends, so closing the sheet must not release the
        // window under it.
        window.isReleasedWhenClosed = false
        return window
    }

    /// Puts the scroll view of the text and the OK button in the window's content, laid out at the size the sheet
    /// shows them at: the text fills the sheet above the button, and the button sits at the bottom right. Every view
    /// the constraints place gives up the sizing of its own frame first, so nothing fights the constraints.
    private func buildContent() {
        let text = textScroll()
        let ok = okButton()
        let content = NSView()
        content.addSubview(text)
        content.addSubview(ok)
        window.contentView = content
        NSLayoutConstraint.activate([
            text.topAnchor.constraint(equalTo: content.topAnchor, constant: Self.padding),
            text.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: Self.padding),
            text.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -Self.padding),
            text.heightAnchor.constraint(greaterThanOrEqualToConstant: Self.textMinHeight),
            ok.topAnchor.constraint(equalTo: text.bottomAnchor, constant: Self.padding),
            ok.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -Self.padding),
            ok.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -Self.padding)
        ])
    }

    /// The licence text in a scroll view: the standard scrollable text view, read-only and selectable, in the
    /// fixed-width font the standard licence text is written in.
    private func textScroll() -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        if let text = scroll.documentView as? NSTextView {
            text.isEditable = false
            text.isSelectable = true
            text.font = NSFont.monospacedSystemFont(ofSize: Self.textSize, weight: .regular)
            text.string = AboutContent.licenceSheetText(bundledLicence: Self.bundledLicence())
            text.setAccessibilityLabel("AGPL-3.0-only licence text")
        }
        return scroll
    }

    /// The full licence text the build copies into the app bundle as `LICENSE`, or nil when the bundle holds no such
    /// file, as in a run from `swift run`. A file that is there but cannot be read is logged and read as missing, so
    /// the sheet still shows the notice and the address of the full text.
    private static func bundledLicence() -> String? {
        guard let url = Bundle.main.url(forResource: "LICENSE", withExtension: nil) else { return nil }
        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch {
            Log.app.error("The licence file in the app bundle could not be read: \(error.touchbaraMessage)")
            return nil
        }
    }

    /// The OK button at the bottom right of the sheet, which ends the sheet with the Return key as well as with a
    /// click. The button names the target the sheet holds, and leaves the size of its own frame to the constraints.
    private func okButton() -> NSButton {
        let button = NSButton(title: "OK", target: okTarget, action: #selector(okTarget.endSheet(_:)))
        button.translatesAutoresizingMaskIntoConstraints = false
        button.bezelStyle = .rounded
        button.keyEquivalent = "\r"
        button.setAccessibilityLabel("OK")
        return button
    }

    /// The object the OK button of the sheet names in its action: the sheet is a plain class, so the action is not a
    /// method of the sheet, and this is the target the button finds while the sheet lives.
    private final class OkTarget: NSObject {
        /// Ends the sheet: the window that lifts the sheet is asked to end it, which is the way a sheet is closed, and
        /// the window of the sheet closes itself when no window lifts it.
        @objc func endSheet(_ sender: NSButton) {
            guard let window = sender.window else { return }
            guard let parent = window.sheetParent else {
                window.close()
                return
            }
            parent.endSheet(window)
        }
    }
}
