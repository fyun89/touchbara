import AppKit
import TouchbaraCore

/// The General tab's own block: the header line with the name of the app and its version, and below it the
/// two-column form, whose first row is the Bar block, then a line, then the Mini screen row, then a line, and then the
/// updates, support and about rows. The buttons whose feature is not there yet are disabled and say so beside them in
/// words, and "View Licence" opens the whole licence text in a sheet on the settings window.
///
/// The tab of the settings window keeps the views of the sections and not the sections themselves, and a control keeps
/// its target only weakly, so nothing would hold the objects that answer the actions of the rows. The section hands
/// them to its own view instead: the view lives as long as the tab, and every object in it lives as long as the view.
final class GeneralSettingsSection: SettingsSection {
    /// The section's view: the header line, and the form below it. It is a `SectionView`, so that it can also hold
    /// the objects that answer the actions of its rows. Its height comes from its rows and from no fixed number, so the
    /// stack of the tab lays the sections out under each other.
    let view: NSView

    /// The object that answers "View Licence": the target of that button and the holder of the sheet while it shows.
    /// The button reaches the sheet through this object and not through the section, so nothing here names the section
    /// back, and no cycle is built.
    private let licenceOpener = LicenceOpener()

    /// The object that answers "Source Code on GitHub": the target of that button, which opens the project page
    /// in the default browser. The view keeps it alive, as it keeps the licence opener.
    private let sourceCodeOpener = SourceCodeOpener()

    /// The object that answers "Buy Felix a coffee": the target of that button, which opens the support page in the
    /// default browser. The view keeps it alive, as it keeps the other openers.
    private let buyACoffeeOpener = BuyACoffeeOpener()

    /// The name of the app at the left of the header line, in bold, so the header reads as the title of the tab.
    private let titleLabel = NSTextField(labelWithString: "Touchbara")

    /// The version of the app at the right of the header line, in the secondary colour and selectable, so the number
    /// can be copied out of the window.
    private let versionLabel = NSTextField(labelWithString: "")

    /// The rows of the form: the name of a group in the left column and its controls in the right one.
    private let form = NSGridView(numberOfColumns: 2, rows: 0)

    /// The margins and the gaps of the section: 20 pt around it, as every tab keeps, 8 pt between a control and the
    /// words beside it, and 12 pt between two rows.
    private static let margin: CGFloat = 20
    private static let gap: CGFloat = 8
    private static let rowSpacing: CGFloat = 12

    /// The symbol that marks a link out of the app: the arrow after the title of a button. The support button shows it
    /// beside the button instead, since a button holds one image and the coffee cup takes that place.
    private static let linkSymbolName = "arrow.up.forward.square"

    /// The symbol of the support button: a coffee cup before its title.
    private static let coffeeSymbolName = "cup.and.saucer.fill"

    /// Builds the section over the Bar block and the Mini screen row it places in its form: the header line, and
    /// the rows, the Bar block first. The controls are added in that order
    /// too, which is the tab order: the Bar block, then the Mini screen checkbox, its side pop-up and its two
    /// opacity sliders, then Check for Updates, the coffee button, View Licence, Source Code on GitHub. The
    /// openers join the list of the view before the row that owns a button names one of them as its target.
    init(bar: BarSettingsSection, miniScreen: MiniScreenSettingsSection) {
        let section = SectionView()
        section.keepAlive.append(licenceOpener)
        section.keepAlive.append(sourceCodeOpener)
        section.keepAlive.append(buyACoffeeOpener)
        view = section
        styleHeader()
        addRows(bar: bar, miniScreen: miniScreen)
        build()
    }

    /// The header line: the name of the app in bold at the left, and the version of the app at the right in the
    /// secondary colour, selectable so that the number can be copied.
    private func styleHeader() {
        titleLabel.font = NSFont.boldSystemFont(ofSize: 13)
        versionLabel.stringValue = versionLine
        versionLabel.textColor = .secondaryLabelColor
        versionLabel.isSelectable = true
    }

    /// The version line of the header: the version and the build number of the bundle, or the line the words of
    /// `AboutContent` give when the bundle holds neither, as a run from the source does.
    private var versionLine: String {
        AboutContent.versionLine(
            shortVersion: bundleValue("CFBundleShortVersionString"), build: bundleValue("CFBundleVersion"))
    }

    /// One value of the app's Info.plist, or nil when the bundle has no such key or the key holds something else.
    private func bundleValue(_ key: String) -> String? {
        Bundle.main.object(forInfoDictionaryKey: key) as? String
    }

    /// The rows of the form: the Bar block, a line, the Mini screen row, a line,
    /// Updates, a line, the support row, which has no name, a line, and About.
    /// The names of the groups end at the same place in the left column, and the controls of a row start beside them.
    /// The Bar block is a row of this form, so its controls line up with the other controls of the tab. The
    /// Mini screen row holds two lines of controls, the checkbox and the side pop-up above the two opacity
    /// sliders, and its name sits beside the first of them.
    private func addRows(bar: BarSettingsSection, miniScreen: MiniScreenSettingsSection) {
        form.rowSpacing = Self.rowSpacing
        form.columnSpacing = Self.gap
        form.column(at: 0).xPlacement = NSGridCell.Placement.trailing
        form.column(at: 1).xPlacement = NSGridCell.Placement.leading
        // The names column is exactly as wide as its widest name, so the controls column takes the rest of the form.
        // With no fixed width the spare width is shared between the two columns, and the share differs from one layout
        // to the next.
        form.column(at: 0).width = ceil(Self.widestName())
        let barRow = form.addRow(with: [rowLabel("Bar"), bar.view])
        barRow.yPlacement = NSGridCell.Placement.top
        // The Bar block fills the controls column, so the list of the apps reaches the trailing margin of the form.
        form.cell(for: bar.view)?.xPlacement = NSGridCell.Placement.fill
        form.addRow(with: [NSView(), separator()])
        // The Mini screen row holds two lines, and its name sits beside the first of them, as the name of the
        // About group does, so the block reads as one group and not as two rows of the form.
        let miniScreenRow = form.addRow(with: [rowLabel("Mini screen"), miniScreen.view])
        miniScreenRow.yPlacement = NSGridCell.Placement.top
        form.addRow(with: [NSView(), separator()])
        form.addRow(with: [rowLabel("Updates"), updatesRow()])
        form.addRow(with: [NSView(), separator()])
        form.addRow(with: [rowLabel(""), supportRow()])
        form.addRow(with: [NSView(), separator()])
        let about = form.addRow(with: [rowLabel("About"), aboutRow()])
        // The name of the About group sits beside the first line of its block, and not in the middle of it.
        about.yPlacement = NSGridCell.Placement.top
    }

    /// The width of the widest name of the form, at the size a label draws it: the width the names column needs.
    private static func widestName() -> CGFloat {
        let names = ["Bar", "Mini screen", "Updates", "About"]
        return names.map { NSTextField(labelWithString: $0).intrinsicContentSize.width }.max() ?? 0
    }

    /// Puts the header and the form in the view and lays them out: the margins of the tab around them, the header at
    /// the top of the section, and the form below the header down to the bottom margin. Every constraint follows the
    /// rows, so the view takes the height its content needs.
    private func build() {
        view.translatesAutoresizingMaskIntoConstraints = false
        for subview in [titleLabel, versionLabel, form] as [NSView] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: SettingsTabViewController.contentSize.width),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: Self.margin),
            titleLabel.topAnchor.constraint(equalTo: view.topAnchor, constant: Self.margin),
            versionLabel.firstBaselineAnchor.constraint(equalTo: titleLabel.firstBaselineAnchor),
            versionLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -Self.margin),
            versionLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor),
            form.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: Self.margin),
            form.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -Self.margin),
            form.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: Self.rowSpacing),
            form.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -Self.margin)
        ])
    }

    /// The Updates row: the check button, disabled until there is something to check, and the words beside it that
    /// say so.
    private func updatesRow() -> NSView {
        let button = pushButton(title: "Check for Updates", isEnabled: false)
        return controlRow([button], caption: AboutContent.comingSoon)
    }

    /// The support row: the "Buy Felix a coffee" button, with a coffee cup before its title and the arrow that marks a
    /// link out of the app beside it. It opens the support page in the default browser, so no words sit beside it.
    private func supportRow() -> NSView {
        let button = pushButton(
            title: AboutContent.buyACoffeeTitle, isEnabled: true, target: buyACoffeeOpener,
            action: #selector(buyACoffeeOpener.openBuyACoffee(_:)))
        showSymbol(named: Self.coffeeSymbolName, on: button, at: .imageLeading)
        return controlRow([button, linkMark()])
    }

    /// The About row: the licence line and the warranty line above the two buttons of the group. "View Licence"
    /// opens the licence sheet, and "Source Code on GitHub" opens the project page. Each button names the opener it
    /// targets, and the view keeps that opener alive.
    private func aboutRow() -> NSView {
        let licence = secondaryLabel(AboutContent.licenceLine, selectable: true)
        let warranty = secondaryLabel(AboutContent.warrantyLine, selectable: true)
        let lines = NSStackView(views: [licence, warranty])
        lines.orientation = .vertical
        lines.alignment = .leading
        lines.spacing = Self.gap
        let viewLicence = pushButton(
            title: "View Licence", isEnabled: true, target: licenceOpener,
            action: #selector(licenceOpener.showLicence(_:)))
        let sourceCode = pushButton(
            title: AboutContent.sourceCodeTitle, isEnabled: true, showsLink: true, target: sourceCodeOpener,
            action: #selector(sourceCodeOpener.openSourceCode(_:)))
        let buttons = controlRow([viewLicence, sourceCode])
        let row = NSStackView(views: [lines, buttons])
        row.orientation = .vertical
        row.alignment = .leading
        row.spacing = Self.gap
        return row
    }

    /// The controls of one row with the words beside them: the controls first, in the order the tab reaches them with
    /// Tab, and the words 8 pt after the last one.
    private func controlRow(_ controls: [NSView], caption: String? = nil) -> NSStackView {
        let row = NSStackView(views: controls)
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = Self.gap
        if let caption {
            row.addArrangedSubview(secondaryLabel(caption, selectable: false))
        }
        return row
    }

    /// A push button of the form: rounded, named by its title, and disabled while its feature is not there. A
    /// disabled button has no target, so it cannot be pressed by any route, and the words VoiceOver reads carry the
    /// state of the button too.
    private func pushButton(
        title: String, isEnabled: Bool, showsLink: Bool = false, target: Any? = nil, action: Selector? = nil
    ) -> NSButton {
        let pressedTarget: Any? = isEnabled ? target : nil
        let button = NSButton(title: title, target: pressedTarget, action: action)
        button.bezelStyle = .rounded
        button.isEnabled = isEnabled
        button.setAccessibilityLabel(spokenLabel(title: title, isEnabled: isEnabled))
        if showsLink {
            showLink(on: button)
        }
        return button
    }

    /// The arrow after the title of a button that opens a page outside the app. It is a template image, so the arrow
    /// takes the colour of the button's own title and dims with it while the button is disabled.
    private func showLink(on button: NSButton) {
        showSymbol(named: Self.linkSymbolName, on: button, at: .imageTrailing)
    }

    /// Puts a system symbol on a button beside its title, as a template image: the symbol takes the colour of the
    /// title and dims with it while the button is disabled. A name the system does not know leaves the button bare.
    private func showSymbol(named name: String, on button: NSButton, at position: NSControl.ImagePosition) {
        guard let image = Self.templateSymbol(named: name) else {
            return
        }
        button.image = image
        button.imagePosition = position
    }

    /// The arrow that marks a link out of the app, shown beside a button that already holds its own image. It is a
    /// template image in the colour of a button's title, and it is not an accessible element, because the button
    /// names the link.
    private func linkMark() -> NSImageView {
        let mark = NSImageView()
        mark.image = Self.templateSymbol(named: Self.linkSymbolName)
        mark.contentTintColor = .controlTextColor
        mark.setAccessibilityElement(false)
        return mark
    }

    /// A system symbol as a template image, or nil when the system has no symbol of that name.
    private static func templateSymbol(named name: String) -> NSImage? {
        let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        image?.isTemplate = true
        return image
    }

    /// One name of a group in the left column of the form. It is in the main label colour and right aligned, so a
    /// row name never reads as a line of secondary text, and every name ends at the same place.
    private func rowLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.alignment = .right
        label.textColor = .labelColor
        return label
    }

    /// A line of words in the secondary colour: the words beside a control whose feature is not there yet, and the
    /// two lines of the About block, which are selectable so that they can be copied out of the window.
    private func secondaryLabel(_ text: String, selectable: Bool) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.textColor = .secondaryLabelColor
        label.isSelectable = selectable
        return label
    }

    /// The line between two groups of rows: one under the Bar block, one under the Mini screen row, one
    /// between Updates and the coffee button, and one between the coffee button and About.
    private func separator() -> NSBox {
        let box = NSBox()
        box.boxType = .separator
        return box
    }

    /// The words VoiceOver reads for a button: its title, and the words beside it as well while the feature is not
    /// there yet, so that a disabled button is not told by its look alone.
    private func spokenLabel(title: String, isEnabled: Bool) -> String {
        isEnabled ? title : "\(title), \(AboutContent.comingSoon.lowercased())"
    }

    /// The view of the section, and the holder of the objects that answer the actions of its rows. The tab of the
    /// settings window keeps the views of the sections and nothing else of them, and a control keeps its target only
    /// weakly, so a target that the section owned would be freed before the window closes and a press would go
    /// nowhere.
    private final class SectionView: NSView {
        /// The objects that answer the actions of this view: nothing frees them while the view lives, so a button that
        /// names one of them as its target still finds it when it is pressed.
        var keepAlive: [AnyObject] = []
    }

    /// The object that opens the licence sheet, which is the target of the "View Licence" button. It is an `NSObject`
    /// because an action is a method the Objective-C runtime looks up by name, and it never names the section or the
    /// view of the section, so the list of the view that holds it builds no cycle.
    private final class LicenceOpener: NSObject {
        /// The sheet while it shows. The settings window keeps the window of the sheet and not the sheet itself, so
        /// the opener holds the sheet here and lets it go when the sheet ends.
        private var sheet: LicenceSheet?

        /// Opens the licence sheet on the window that holds the button, and holds the sheet while the sheet shows.
        /// Nothing happens while the button is in no window, so a sheet never opens with nowhere to hang.
        @objc func showLicence(_ sender: NSButton) {
            guard let window = sender.window else { return }
            let sheet = LicenceSheet()
            self.sheet = sheet
            window.beginSheet(sheet.window) { [weak self] _ in
                self?.sheet = nil
            }
        }
    }

    /// The object that opens the project page: the target of the "Source Code on GitHub" button. It is an `NSObject`
    /// like `LicenceOpener`, because the Objective-C runtime looks up an action by name. It never names the section
    /// or its view, so the view that keeps it builds no cycle.
    private final class SourceCodeOpener: NSObject {
        /// Opens the project address in the default browser. A text that does not read as a link, or a browser that
        /// does not open it, is logged as an error rather than passed over.
        @objc func openSourceCode(_ sender: NSButton) {
            guard let url = URL(string: AboutContent.sourceCodeAddress) else {
                Log.app.error("The source code address is not a link: \(AboutContent.sourceCodeAddress)")
                return
            }
            guard NSWorkspace.shared.open(url) else {
                Log.app.error("The browser did not open \(AboutContent.sourceCodeAddress)")
                return
            }
        }
    }

    /// The object that opens the support page: the target of the "Buy Felix a coffee" button. It is an `NSObject`
    /// like `SourceCodeOpener`, because the Objective-C runtime looks up an action by name. It never names the section
    /// or its view, so the view that keeps it builds no cycle.
    private final class BuyACoffeeOpener: NSObject {
        /// Opens the support address in the default browser. A text that does not read as a link, or a browser that
        /// does not open it, is logged as an error rather than passed over.
        @objc func openBuyACoffee(_ sender: NSButton) {
            guard let url = URL(string: AboutContent.buyACoffeeAddress) else {
                Log.app.error("The support address is not a link: \(AboutContent.buyACoffeeAddress)")
                return
            }
            guard NSWorkspace.shared.open(url) else {
                Log.app.error("The browser did not open \(AboutContent.buyACoffeeAddress)")
                return
            }
        }
    }
}
