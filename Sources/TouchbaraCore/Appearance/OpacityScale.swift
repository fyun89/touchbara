/// The one home of the opacity slider rule: the range the sliders offer, the step between two
/// values on it, the number of ticks they draw, the value a slider may hold, and the numbers and words
/// those values read as. The Classic bar slider of the Appearance tab and the two opacity sliders of the
/// mini screen's settings row both read it, so neither keeps a rule of its own and neither offers a set of
/// steps the other does not. Pure.
public enum OpacityScale {
    /// The opacities the sliders offer, both ends included: a fraction from 30 to 100 percent.
    public static let range: ClosedRange<Double> = 0.3...1

    /// How many percent one step of the sliders is: five percent, so twenty steps fill one whole of opacity.
    public static let percentStep: Int = 5

    /// How many ticks the sliders draw: one on every step from the lower end of the range to the upper one,
    /// which is fifteen from 30 to 100 percent in five percent jumps. Counted from the range and the step
    /// instead of being written a second time, so the count cannot drift away from the values it accepts.
    public static let tickCount: Int =
        (percent(range.upperBound) - percent(range.lowerBound)) / percentStep + 1

    /// The nearest allowed step inside `range`.
    ///
    /// A value between two steps moves to the nearer step, and a half step rounds away from zero, so 0.325
    /// gives 0.35. A value outside the range is held to its nearer end, since no tick sits under one. NaN,
    /// which a broken reading can hold, gives `fallback`, the caller's own default. The value is counted in
    /// whole steps and divided once, so a value already on a step comes back equal to the literal.
    public static func stepped(_ value: Double, fallback: Double) -> Double {
        guard !value.isNaN else { return fallback }
        let stepsPerWhole = 100.0 / Double(percentStep)
        let stepped = (value * stepsPerWhole).rounded() / stepsPerWhole
        return min(max(stepped, range.lowerBound), range.upperBound)
    }

    /// The opacity as a whole number of percent, the number a slider shows beside it. Callers pass an opacity
    /// that came from `stepped`, which is always a finite number inside the range.
    public static func percent(_ opacity: Double) -> Int {
        Int((opacity * 100).rounded())
    }

    /// The opacity as the text beside a slider: the percent, one normal space and the percent sign, written
    /// the same way as the percents elsewhere in the app, so that it wraps like ordinary text.
    public static func text(_ opacity: Double) -> String {
        "\(percent(opacity)) %"
    }

    /// The opacity as the words VoiceOver reads for a slider: the number and the word percent, since a spoken
    /// percent sign is read as noise.
    public static func spokenText(_ opacity: Double) -> String {
        "\(percent(opacity)) percent"
    }
}
