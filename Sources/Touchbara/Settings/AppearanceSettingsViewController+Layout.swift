import AppKit
import TouchbaraCore

/// The measurements of the Appearance tab: the size the tab asks the window for, the room around its rows,
/// the space between two rows, the width of the column the group names sit in, the room an indented row
/// keeps, the sizes of the wells, of the opacity slider and of the value beside it, and the height of the
/// preview. Private to this file, since no other file lays the tab out.
private enum Measure {
    /// The size the tab asks the window for: 760 pt wide, as every tab is, and 400 pt of content.
    static let contentSize: NSSize = NSSize(width: 760, height: 400)
    /// The room around the rows: 20 pt above, at the left and at the right, as every tab keeps.
    static let margin: CGFloat = 20
    /// The space between two rows.
    static let rowSpacing: CGFloat = 12
    /// The space between a control and the words beside it.
    static let gap: CGFloat = 8
    /// The small space between two lines of one block, like a radio button and the rows under it.
    static let tightGap: CGFloat = 4
    /// The width of the column the group names sit in: every name ends here, so every row starts beside it.
    static let labelColumnWidth: CGFloat = 90
    /// The room an indented row keeps: the controls of a style sit 24 pt in under its radio button.
    static let indent: CGFloat = 24
    /// The width of a colour well in the minimal style.
    static let wellWidth: CGFloat = 44
    /// The height of a colour well in the minimal style.
    static let wellHeight: CGFloat = 24
    /// The width of the opacity slider.
    static let sliderWidth: CGFloat = 200
    /// The width of the value of the opacity, which is right aligned.
    static let valueWidth: CGFloat = 52
    /// The height of the preview.
    static let previewHeight: CGFloat = 72
    /// The size of the triangle that marks a line, on both sides of its words.
    static let triangleSize: CGFloat = 14
    /// The width of the rows: the content width less the two margins, which is also the width the line under
    /// the buttons wraps at.
    static let rowWidth: CGFloat = 720
    /// The size of the footnote.
    static let footnoteSize: CGFloat = 11
}

/// The words of the tab that no control owns: the word above the preview, the names of the two groups in the
/// column at the left, the words of the rows, the caption of "Show labels", the note of the glass, the
/// footnote of the asterisk and the name of the symbol that marks a problem. Private to this file,
/// since only this file builds those views.
private enum Words {
    /// The word above the preview.
    static let preview = "Preview"
    /// The name of the style group.
    static let style = "Style"
    /// The name of the labels group.
    static let labels = "Labels"
    /// The word before the Classic colour well.
    static let colour = "Colour"
    /// The word before the opacity slider.
    static let opacity = "Opacity"
    /// The word before the tint well.
    static let tint = "Tint"
    /// What "Show labels" does when it is off.
    static let labelsCaption = "Off: items with an icon show only the icon."
    /// The note of the glass: its transparency belongs to macOS, not to this tab.
    static let glassNote = "Glass transparency is controlled by macOS System Settings."
    /// The footnote of the asterisk on the Liquid Glass radio.
    static let footnote = "* Follows the Liquid Glass setting in macOS System Settings, Appearance."
    /// The name of the SF Symbol that marks a line with a problem.
    static let warningName = "exclamationmark.triangle"
}

/// Builds the views of the Appearance tab: the config line, the preview, the two style blocks, the labels
/// row, the buttons, the line under the buttons and the footnote, in one vertical stack with 20 pt around it
/// and 12 pt between its rows. The views and the actions belong to the class in its own file; this file only
/// builds them and lays them out. Main thread only.
extension AppearanceSettingsViewController {
    /// Builds the view of the tab: the stack of its rows, the actions of its controls, the look of them and
    /// the size the tab asks the window for. A hidden row takes no room, so the config line and the line
    /// under the buttons do not push the rows apart while they say nothing.
    func buildLayout() {
        let tab = NSView()
        let rows = NSStackView()
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = Measure.rowSpacing
        rows.detachesHiddenViews = true
        rows.translatesAutoresizingMaskIntoConstraints = false
        tab.addSubview(rows)
        addRows(to: rows)
        wireActions()
        configureControls()
        pinRows(rows, in: tab)
        view = tab
        preferredContentSize = Measure.contentSize
    }

    /// Adds the rows in the order they show, which is also the order the Tab key reaches the controls: the
    /// config line, the preview, the two styles, a line, the labels row, a line, the buttons, the line under
    /// the buttons and the footnote. A row that takes the width of the stack joins the stack first, since a
    /// width constraint can only be activated between views that share a view hierarchy.
    private func addRows(to rows: NSStackView) {
        rows.addArrangedSubview(configLine())
        addPreviewRow(to: rows)
        rows.addArrangedSubview(styleRow())
        addSeparator(to: rows)
        rows.addArrangedSubview(labelsRow())
        addSeparator(to: rows)
        addButtonsRow(to: rows)
        rows.addArrangedSubview(applyLine())
        rows.addArrangedSubview(footnote())
    }

    /// Puts the stack 20 pt in from the top, from the left and from the right of the tab. Its height is left
    /// free, so the rows take the room they need and the window sizes the tab around them.
    private func pinRows(_ rows: NSStackView, in tab: NSView) {
        NSLayoutConstraint.activate([
            rows.leadingAnchor.constraint(equalTo: tab.leadingAnchor, constant: Measure.margin),
            rows.trailingAnchor.constraint(equalTo: tab.trailingAnchor, constant: -Measure.margin),
            rows.topAnchor.constraint(equalTo: tab.topAnchor, constant: Measure.margin)
        ])
    }

    /// The config line at the top: the triangle, the reason the config file cannot be used in the system red,
    /// and "Open Config Folder". It is hidden while the file can be used.
    private func configLine() -> NSStackView {
        fill(configRow, tint: .systemRed)
        configRow.addArrangedSubview(configLineLabel)
        configRow.addArrangedSubview(openFolderButton)
        return configRow
    }

    /// The line under the buttons after an Apply: the triangle and the words of the report, in the secondary
    /// colour and allowed to wrap at the width of the rows. It is hidden while there is nothing to say.
    private func applyLine() -> NSStackView {
        fill(applyRow, tint: .secondaryLabelColor)
        applyRow.alignment = .top
        applyRow.addArrangedSubview(applyLineLabel)
        return applyRow
    }

    /// The preview row: the word "Preview" in the secondary colour at the left, and the preview beside it,
    /// which takes the rest of the width at its own height. The preview shows the draft and is the only
    /// feedback while the bar is hidden. The row joins the stack before its width is tied to the
    /// stack's, since a constraint can only be activated between views that share a view hierarchy.
    private func addPreviewRow(to rows: NSStackView) {
        let name = secondaryLabel(Words.preview)
        let row = NSView()
        row.translatesAutoresizingMaskIntoConstraints = false
        name.translatesAutoresizingMaskIntoConstraints = false
        previewView.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(name)
        row.addSubview(previewView)
        rows.addArrangedSubview(row)
        NSLayoutConstraint.activate([
            row.widthAnchor.constraint(equalTo: rows.widthAnchor),
            name.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            name.centerYAnchor.constraint(equalTo: previewView.centerYAnchor),
            previewView.leadingAnchor.constraint(equalTo: name.trailingAnchor, constant: Measure.gap),
            previewView.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            previewView.topAnchor.constraint(equalTo: row.topAnchor),
            previewView.bottomAnchor.constraint(equalTo: row.bottomAnchor),
            previewView.heightAnchor.constraint(equalToConstant: Measure.previewHeight)
        ])
    }

    /// The style section: the name of the group in the column at the left, and the two style blocks in the
    /// column beside it, one under the other with 8 pt between them.
    private func styleRow() -> NSView {
        let name = groupLabel(Words.style)
        let styles = NSStackView(views: [classicBlock(), glassBlock()])
        styles.orientation = .vertical
        styles.alignment = .leading
        styles.spacing = Measure.gap
        styles.detachesHiddenViews = true
        let row = NSStackView(views: [name, styles])
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = Measure.gap
        return row
    }

    /// The labels section: the name of the group in the column at the left, the checkbox, and the caption
    /// under it that says what "off" does.
    private func labelsRow() -> NSView {
        let name = groupLabel(Words.labels)
        let caption = secondaryLabel(Words.labelsCaption)
        let column = block([labelsCheck, caption])
        let row = NSStackView(views: [name, column])
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = Measure.gap
        return row
    }

    /// The Classic block: the radio, then the colour and the opacity indented under it, then the light-colour
    /// note. Its own controls are off while Liquid Glass is the chosen style, and both branches are kept, so
    /// the values come back when the style comes back.
    private func classicBlock() -> NSStackView {
        block([classicRadio, classicControls(), lightColourNote()])
    }

    /// The Liquid Glass block: the radio, then the tint well with its word and "No tint" indented under it,
    /// then the note that says glass transparency belongs to macOS.
    private func glassBlock() -> NSStackView {
        block([glassRadio, tintRow(), secondaryLabel(Words.glassNote)])
    }

    /// The Classic controls, indented 24 pt: the colour well with its word, the opacity slider with its word,
    /// and the value of the opacity beside them, which is 52 pt wide and right aligned so the number never
    /// pushes the row.
    private func classicControls() -> NSStackView {
        let parts: [NSView] = [
            indent(), wordLabel(Words.colour), classicWell, wordLabel(Words.opacity), opacitySlider,
            opacityValueLabel
        ]
        return line(parts)
    }

    /// The tint controls, indented 24 pt: the tint well with its word and the "No tint" checkbox beside it.
    private func tintRow() -> NSStackView {
        line([indent(), wordLabel(Words.tint), tintWell, noTintCheck])
    }

    /// The note under the Classic colour: the triangle and the words of `AppearanceRules` in the secondary
    /// colour, indented as far as the controls the note speaks of, hidden while the colour is not light.
    private func lightColourNote() -> NSStackView {
        fill(lightNoteRow, tint: .secondaryLabelColor)
        lightNoteRow.addArrangedSubview(secondaryLabel(AppearanceRules.lightColourNote))
        return lightNoteRow
    }

    /// The buttons: "Restore Defaults" at the left, the room the three do not use between them, and "Revert"
    /// and "Apply" at the right, which is the default button on Return. The row joins the stack before its
    /// width is tied to the stack's.
    private func addButtonsRow(to rows: NSStackView) {
        let row = line([restoreButton, spacer(), revertButton, applyButton])
        rows.addArrangedSubview(row)
        row.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
    }

    /// The footnote of the asterisk on the Liquid Glass radio: in the secondary colour at 11 pt.
    private func footnote() -> NSTextField {
        let label = secondaryLabel(Words.footnote)
        label.font = NSFont.systemFont(ofSize: Measure.footnoteSize)
        return label
    }

    /// A line between two groups of rows: as wide as the rows, so it reads as a line across the tab, and one
    /// point high, which is what a separator box draws. The line joins the stack before its width is tied to it.
    private func addSeparator(to rows: NSStackView) {
        let box = NSBox()
        box.boxType = .separator
        rows.addArrangedSubview(box)
        box.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
        box.heightAnchor.constraint(equalToConstant: 1).isActive = true
    }

    /// The room an indented row keeps: an empty 24 pt wide view at the head of the row, which is how a row
    /// under a radio button is pushed in, since a stack keeps its arranged subviews at its own edge.
    private func indent() -> NSView {
        let spacer = NSView()
        spacer.widthAnchor.constraint(equalToConstant: Measure.indent).isActive = true
        return spacer
    }

    /// The space between the buttons: a view with no size of its own and a weak pull to keep its size, so the
    /// stack gives it the room the buttons leave and the group at the right stays at the right edge of the
    /// tab.
    private func spacer() -> NSView {
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return spacer
    }

    /// Puts the triangle at the head of `row` and lays the row out as a line of controls with the triangle,
    /// its words and the control beside it, each centred on the line.
    private func fill(_ row: NSStackView, tint: NSColor) {
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = Measure.gap
        row.detachesHiddenViews = true
        row.addArrangedSubview(warningView(tint: tint))
    }

    /// A horizontal stack of `views` with 8 pt between them, each centred on the line: the shape of every row
    /// that holds controls beside words.
    private func line(_ views: [NSView]) -> NSStackView {
        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = Measure.gap
        row.detachesHiddenViews = true
        return row
    }

    /// A vertical stack of `views` with 4 pt between them, kept at the left: the shape of a radio button and
    /// the rows under it.
    private func block(_ views: [NSView]) -> NSStackView {
        let column = NSStackView(views: views)
        column.orientation = .vertical
        column.alignment = .leading
        column.spacing = Measure.tightGap
        column.detachesHiddenViews = true
        return column
    }

    /// The name of a group in the column at the left: in the main label colour, right aligned and 90 pt wide,
    /// so every name ends at the same place and the row beside it starts beside them.
    private func groupLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.alignment = .right
        label.textColor = .labelColor
        label.widthAnchor.constraint(equalToConstant: Measure.labelColumnWidth).isActive = true
        return label
    }

    /// A word that names a control: "Colour", "Opacity" and "Tint", in the main label colour like every other
    /// word of the rows.
    private func wordLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.textColor = .labelColor
        return label
    }

    /// A line of words in the secondary colour: a caption beside a control, a note, and the footnote.
    private func secondaryLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.textColor = .secondaryLabelColor
        return label
    }

    /// The triangle that marks a line, tinted with `tint`: a template image, so the tint is the colour it
    /// shows in, and a small frame of its own, so a line is marked by more than its colour alone.
    private func warningView(tint: NSColor) -> NSImageView {
        let view = NSImageView(frame: .zero)
        view.image = Self.warningImage()
        view.contentTintColor = tint
        view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: Measure.triangleSize),
            view.heightAnchor.constraint(equalToConstant: Measure.triangleSize)
        ])
        return view
    }

    /// The triangle image as a template, so the view it sits in gives it its colour, or nil when the system
    /// knows no such symbol, which leaves the words of the line to say it.
    private static func warningImage() -> NSImage? {
        let name = Words.warningName
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: "Warning") else {
            return nil
        }
        image.isTemplate = true
        return image
    }

    /// Gives the controls their look: the two wells in the minimal style at 44 by 24, the
    /// slider from 0.3 to 1 with a tick on every five percent step, the buttons rounded with "Apply" the
    /// default button on Return, the words VoiceOver reads, and the text of the lines.
    private func configureControls() {
        configureWells()
        configureOpacitySlider()
        configureButtons()
        configureText()
    }

    /// The two colour wells: the minimal style, 44 by 24, and the name VoiceOver reads for each of them.
    private func configureWells() {
        for well in [classicWell, tintWell] {
            well.colorWellStyle = .minimal
            well.widthAnchor.constraint(equalToConstant: Measure.wellWidth).isActive = true
            well.heightAnchor.constraint(equalToConstant: Measure.wellHeight).isActive = true
        }
        classicWell.setAccessibilityLabel("Classic bar colour")
        tintWell.setAccessibilityLabel("Liquid Glass tint")
    }

    /// The opacity slider: 0.3 to 1, a tick on every five percent step and only tick values, so the value
    /// only lands on a step and the arrow keys step by five percent. Its width is 200 pt and VoiceOver
    /// reads it as the opacity of the classic bar.
    private func configureOpacitySlider() {
        opacitySlider.minValue = OpacityScale.range.lowerBound
        opacitySlider.maxValue = OpacityScale.range.upperBound
        opacitySlider.numberOfTickMarks = OpacityScale.tickCount
        opacitySlider.allowsTickMarkValuesOnly = true
        opacitySlider.widthAnchor.constraint(equalToConstant: Measure.sliderWidth).isActive = true
        opacitySlider.setAccessibilityLabel("Classic bar opacity")
    }

    /// The three push buttons: rounded, with "Apply" the default button on Return.
    private func configureButtons() {
        for button in [restoreButton, revertButton, applyButton] {
            button.bezelStyle = .rounded
        }
        applyButton.keyEquivalent = "\r"
    }

    /// The text of the lines: the reason of a config problem in the system red, the words under the
    /// buttons in the secondary colour, which are allowed to wrap at the width of the rows and never grow past
    /// them, and the value of the opacity in monospaced digits, right aligned, so the number never pushes the
    /// row.
    private func configureText() {
        configLineLabel.textColor = .systemRed
        applyLineLabel.textColor = .secondaryLabelColor
        applyLineLabel.preferredMaxLayoutWidth = Measure.rowWidth
        applyLineLabel.widthAnchor.constraint(lessThanOrEqualToConstant: Measure.rowWidth).isActive = true
        opacityValueLabel.alignment = .right
        opacityValueLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        opacityValueLabel.widthAnchor.constraint(equalToConstant: Measure.valueWidth).isActive = true
    }
}
