import Testing

@testable import TouchbaraCore

/// The one home of the opacity slider rule: a range of fractions from 0.3 to 1 on five percent steps, the value
/// the slider may hold, the percent it reads as and the texts it shows. The Appearance tab's Classic bar slider
/// and the mini screen's two opacity sliders both read this rule, so neither keeps a rule of its own.
@Suite("Opacity scale")
struct OpacityScaleTests {
    @Test("the range is 0.3 to 1, the step is five percent, and there are 15 ticks")
    func rangeStepAndTick() {
        // Input: the scale the sliders offer. Expected: the closed range 0.3 to 1, a step of five percent and 15
        // ticks. Why: the slider offers 30 to 100 percent in five percent jumps, and the mini screen's sliders offer
        // the same values, so one scale holds the numbers the sliders may land on.
        #expect(OpacityScale.range.lowerBound == 0.3)
        #expect(OpacityScale.range.upperBound == 1)
        #expect(OpacityScale.range == 0.3...1)
        #expect(OpacityScale.percentStep == 5)
        #expect(OpacityScale.tickCount == 15)
    }

    @Test("the tick count is the count of steps the range holds")
    func tickCountFollowsTheRange() {
        // Input: the range's two ends read as percents, and the step. Expected: (100 - 30) / 5 + 1 ticks, which is
        // 15. Why: the ticks are drawn from the range and the step, so the count must follow them instead of being
        // written a second time where it could drift away from the values the scale accepts.
        let fromPercent = Int((OpacityScale.range.lowerBound * 100).rounded())
        let toPercent = Int((OpacityScale.range.upperBound * 100).rounded())
        #expect(toPercent - fromPercent == 70)
        #expect((toPercent - fromPercent) / OpacityScale.percentStep + 1 == OpacityScale.tickCount)
    }

    @Test("every value on a step comes back equal to itself")
    func everyStepIsUnchanged() {
        // Input: each of the 15 offered values, 0.30, 0.35, ... 1.00, built as (30 + 5 * n) / 100, stepped with a
        // fallback of 0.5. Expected: the very same value back, compared with == and with no tolerance. Why: the
        // sliders offer only these values, so a value a user saved must come back exactly as it was saved instead
        // of creeping away from its step each time it is stepped.
        for step in 0..<15 {
            let value = Double(30 + 5 * step) / 100
            #expect(OpacityScale.stepped(value, fallback: 0.5) == value, "\(value)")
        }
    }

    @Test("a value between two steps goes to the nearer step, and a half step goes up")
    func betweenStepsMovesToTheNearerStep() {
        // Input: 0.83, which is nearer to 0.85; 0.325, which is exactly half a step above 0.30; and 0.31, which
        // is nearer to 0.30. Expected: 0.85, 0.35 and 0.3. Why: the scale offers five percent steps only, so a
        // value that is not on a step moves to the nearer step, and a half step rounds away from zero.
        #expect(OpacityScale.stepped(0.83, fallback: 0.5) == 0.85)
        #expect(OpacityScale.stepped(0.325, fallback: 0.5) == 0.35)
        #expect(OpacityScale.stepped(0.31, fallback: 0.5) == 0.3)
    }

    @Test("a value below the range steps up to 0.3, and one above it steps down to 1")
    func valuesOutsideTheRangeAreClamped() {
        // Input: 0.2, 0 and -0.4, all below the range, then 1.7 and 5, both above it. Expected: 0.3 for each of
        // the first three and 1 for each of the last two. Why: a value outside the range has no tick under it on
        // the slider, so it is held to the nearer end of the range rather than drawn where no tick is.
        #expect(OpacityScale.stepped(0.2, fallback: 0.5) == 0.3)
        #expect(OpacityScale.stepped(0, fallback: 0.5) == 0.3)
        #expect(OpacityScale.stepped(-0.4, fallback: 0.5) == 0.3)
        #expect(OpacityScale.stepped(1.7, fallback: 0.5) == 1)
        #expect(OpacityScale.stepped(5, fallback: 0.5) == 1)
    }

    @Test("a value that is not a number gives the fallback that was passed in")
    func nanGivesTheFallback() {
        // Input: NaN, once with a fallback of 0.85 and once with a fallback of 1. Expected: the fallback each
        // time, not NaN and not a step. Why: NaN has no place on the slider and must never reach a saved value, so
        // the caller's own default stands in for the broken reading.
        #expect(OpacityScale.stepped(Double.nan, fallback: 0.85) == 0.85)
        #expect(OpacityScale.stepped(Double.nan, fallback: 1) == 1)
    }

    @Test("an opacity reads as a whole number of percent")
    func opacityReadsAsAPercent() {
        // Input: 0.85, 1 and 0.3. Expected: 85, 100 and 30. Why: the number under the slider shows the opacity as
        // a whole percent of the ground it fades, in the same way as the percents elsewhere in the app.
        #expect(OpacityScale.percent(0.85) == 85)
        #expect(OpacityScale.percent(1) == 100)
        #expect(OpacityScale.percent(0.3) == 30)
    }

    @Test("the text is the number, one normal space and the percent sign")
    func textIsThePercentWithASpace() {
        // Input: 0.85, 1 and 0.3. Expected: "85 %", "100 %" and "30 %", each with one normal space before the
        // percent sign and no no-break space. Why: this text sits under the slider, so it is written the same way
        // as the percents elsewhere in the app and wraps like ordinary text.
        #expect(OpacityScale.text(0.85) == "85 %")
        #expect(OpacityScale.text(1) == "100 %")
        #expect(OpacityScale.text(0.3) == "30 %")
        #expect(OpacityScale.text(0.85).contains(" "))
        #expect(OpacityScale.text(0.85).contains("\u{A0}") == false)
        #expect(OpacityScale.text(1).contains("\u{A0}") == false)
    }

    @Test("the spoken text is the number and the word percent")
    func spokenTextIsTheNumberAndTheWord() {
        // Input: 0.85 and 0.3. Expected: "85 percent" and "30 percent". Why: the slider says its value out to
        // VoiceOver, and a spoken sign is read as noise, so the words carry the same number as the text does.
        #expect(OpacityScale.spokenText(0.85) == "85 percent")
        #expect(OpacityScale.spokenText(1) == "100 percent")
        #expect(OpacityScale.spokenText(0.3) == "30 percent")
    }

    @Test("the Appearance tab's opacity rules are this same scale")
    func appearanceRulesShareThisScale() {
        // Input: the range, the stepped value and the percent text asked of both APIs. Expected: the same answer
        // from each. Why: the Classic bar slider and the mini screen sliders must never offer two different sets of
        // steps or two different texts, so one home holds the rule and the older names delegate to it.
        #expect(Appearance.classicOpacityRange == OpacityScale.range)
        #expect(AppearanceRules.steppedOpacity(0.83) == OpacityScale.stepped(0.83, fallback: 1))
        #expect(AppearanceRules.opacityPercent(0.85) == OpacityScale.percent(0.85))
        #expect(AppearanceRules.opacityText(0.85) == OpacityScale.text(0.85))
        #expect(AppearanceRules.opacityText(0.3) == OpacityScale.text(0.3))
    }
}
