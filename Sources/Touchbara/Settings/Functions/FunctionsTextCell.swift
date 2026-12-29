import AppKit
import TouchbaraCore

/// The cell of a heading or a message row of the Hidden list: one line of text.
/// A heading takes the look of a section head, 11 point semibold in the secondary label colour. A message takes the
/// secondary label colour, and the no-match message is centred in the list. Neither can be selected, so the cell
/// holds no action. Main thread only.
final class FunctionsTextCell: NSView {
    /// The identifier the table reuses its text cells by.
    static let reuseID = NSUserInterfaceItemIdentifier("FunctionsTextCell")
    /// The point size of the text of a heading and of a message.
    private static let textSize: CGFloat = 11
    /// The gap in points between the text and the left edge of the cell.
    private static let leadingGap: CGFloat = 8

    private let label = NSTextField(labelWithString: "")
    /// The constraint that holds the text at the left edge, which a heading uses.
    private lazy var leadingConstraint = label.leadingAnchor.constraint(
        equalTo: leadingAnchor, constant: Self.leadingGap)
    /// The constraint that centres the text, which the no-match message uses.
    private lazy var centeredConstraint = label.centerXAnchor.constraint(equalTo: centerXAnchor)

    /// A cell with one line of text, which `configure` sets to a heading or to a message.
    init() {
        super.init(frame: .zero)
        // The table gives the cell the frame of the row it draws, so the cell keeps that frame and lays its label out
        // inside it.
        translatesAutoresizingMaskIntoConstraints = true
        label.translatesAutoresizingMaskIntoConstraints = false
        label.lineBreakMode = .byTruncatingTail
        label.font = .systemFont(ofSize: Self.textSize)
        label.textColor = .secondaryLabelColor
        addSubview(label)
        NSLayoutConstraint.activate([
            leadingConstraint,
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -Self.leadingGap),
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("FunctionsTextCell is created in code only")
    }

    /// Shows the heading `section`: its words in the section-head look, announced as a heading.
    func configure(heading section: HiddenSection) {
        configureHeading(section.heading)
    }

    /// Shows the heading of an installed app's buttons, such as "Herdr Buttons", as a section head.
    func configure(appHeading text: String) {
        configureHeading(text)
    }

    /// Shows `words` in the section-head look, announced as a heading.
    private func configureHeading(_ words: String) {
        label.stringValue = words
        label.font = .systemFont(ofSize: Self.textSize, weight: .semibold)
        setCentered(false)
        setAccessibilityRole(.group)
        setAccessibilityRoleDescription("heading")
        setAccessibilityLabel("\(words), heading")
    }

    /// Shows the message `message` as one line of text, centred when it is the no-match message.
    func configure(message: HiddenMessage) {
        label.stringValue = message.text
        label.font = .systemFont(ofSize: Self.textSize)
        setCentered(message == .noMatch)
        setAccessibilityRole(.staticText)
        setAccessibilityRoleDescription(nil)
        setAccessibilityLabel(message.text)
    }

    /// Centres the text in the cell, or sets it at the left edge, so a reused cell keeps nothing of the row it drew.
    private func setCentered(_ centered: Bool) {
        leadingConstraint.isActive = !centered
        centeredConstraint.isActive = centered
    }
}
