/// The file names of app bundles, as the Hidden list reads them. A bundle's name is its file name with
/// ".app" at the end, in any case, and with at least one character before it.
public enum AppBundleName {
    /// The extension every app bundle's file name ends in, dot included.
    private static let extensionSuffix = ".app"

    /// True when `fileName` names an app bundle: at least one character, then ".app" in any case.
    public static func isBundleName(_ fileName: String) -> Bool {
        fileName.count > extensionSuffix.count && fileName.lowercased().hasSuffix(extensionSuffix)
    }

    /// The name an app is shown under: the file name without its ".app" when it names a bundle, and the file name as it
    /// is otherwise, such as the name of a link or an alias that does not end in ".app".
    public static func plainName(ofFileName fileName: String) -> String {
        guard isBundleName(fileName) else { return fileName }
        return String(fileName.dropLast(extensionSuffix.count))
    }
}
