/// The private frameworks Touchbara uses. Each is opened once, on first use.
public enum PrivateFrameworks {
    /// Dock rect and SkyLight connection calls.
    public static let skyLight = PrivateFramework(
        path: "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight")

    /// Touch Bar status, the virtual Touch Bar size, touch input and the Touch Bar picture stream.
    public static let dfr = PrivateFramework(
        path: "/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation")
}
