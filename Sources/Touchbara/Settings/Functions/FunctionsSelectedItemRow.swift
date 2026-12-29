import AppKit

/// The row under the lists that holds the controls of the one selected item. It shows while exactly one movable
/// Displayed row is selected and keeps its height otherwise, so nothing jumps. It holds the Width control, and the
/// Gap before control of a later lane goes into `contentView` beside it.
final class FunctionsSelectedItemRow: NSView {
    /// The height of the row, in points. The row keeps it whether or not its content shows.
    static let height: CGFloat = 28

    /// The container the controls of the selected item sit in, which the row shows or hides as a whole.
    let contentView: NSView = NSView()
    /// The Width control of the selected item, at the left of the container.
    let widthControls = FunctionsWidthControls()

    /// Builds the row at its fixed height, with the container filling all of it and the Width control at its left.
    init() {
        super.init(frame: .zero)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentView)
        widthControls.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(widthControls)
        NSLayoutConstraint.activate([
            contentView.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentView.topAnchor.constraint(equalTo: topAnchor),
            contentView.bottomAnchor.constraint(equalTo: bottomAnchor),
            heightAnchor.constraint(equalToConstant: Self.height),
            widthControls.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            widthControls.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            widthControls.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("FunctionsSelectedItemRow is created in code only")
    }

    /// Shows or hides the container. The row itself always keeps `height`, so controls appearing do not move the rows
    /// below them.
    func update(isVisible: Bool) {
        contentView.isHidden = !isVisible
    }
}
