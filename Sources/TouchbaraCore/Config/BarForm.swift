/// The `bar` section in its file form. The height is always written. Each of the seven other fields is
/// written only when it is not its default (nil for `mainView` and `secondaryGroup`), so a file that uses
/// the defaults keeps the bytes it has today.
struct BarForm: Encodable {
    let document: ConfigDocument

    private enum Keys: String, CodingKey {
        case height
        case mainView
        case secondaryGroup
        case appMainViews
        case appViewsTakeOver
        case returnSeconds
        case returnClicks
        case fnHold
    }

    func encode(to encoder: Encoder) throws {
        var bar = encoder.container(keyedBy: Keys.self)
        try bar.encode(document.barHeight, forKey: .height)
        if let mainView = document.mainView {
            try bar.encode(mainView.rawValue, forKey: .mainView)
        }
        if let secondaryGroup = document.secondaryGroup {
            try bar.encode(secondaryGroup.rawValue, forKey: .secondaryGroup)
        }
        if !document.appMainViews.isEmpty {
            try bar.encode(document.appMainViews, forKey: .appMainViews)
        }
        if document.appViewsTakeOver != ConfigDocument.defaultAppViewsTakeOver {
            try bar.encode(document.appViewsTakeOver, forKey: .appViewsTakeOver)
        }
        if document.returnSeconds != ConfigDocument.defaultReturnSeconds {
            try bar.encode(document.returnSeconds, forKey: .returnSeconds)
        }
        if document.returnClicks != ConfigDocument.defaultReturnClicks {
            try bar.encode(document.returnClicks.rawValue, forKey: .returnClicks)
        }
        if document.fnHold != ConfigDocument.defaultFnHold {
            try bar.encode(document.fnHold.fileText, forKey: .fnHold)
        }
    }
}
