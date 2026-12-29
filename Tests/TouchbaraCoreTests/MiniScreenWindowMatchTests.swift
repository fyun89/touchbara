import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The choice of which Accessibility window the window a tap on the mini screen named is. The window list gives
/// the target's window number and its frame, Accessibility lists the app's windows front to back and gives
/// each of them a frame, and this rule picks one of those windows. Pure: a test passes candidates and a
/// target and gets back an index or nil, so no test reads or raises a real window.
@Suite("Mini screen window match")
struct MiniScreenWindowMatchTests {
    /// The frame of the window a tap named, in top-left-origin global points, the space Accessibility reads
    /// AXPosition and AXSize in and the window list gives the same bounds in.
    static let target = CGRect(x: 100, y: 200, width: 600, height: 400)
    /// The window number the window list gave for the window a tap named.
    static let targetNumber: CGWindowID = 7

    /// One window of the app as the choice sees it: its window number, which the private lookup may not have
    /// given, and its frame, which Accessibility may not have read. Either is nil when that read failed.
    static func candidate(_ number: CGWindowID?, frame: CGRect?) -> AccessibilityWindowCandidate {
        AccessibilityWindowCandidate(windowNumber: number, frame: frame)
    }

    /// A window known by its number only, its frame unread.
    static func numbered(_ number: CGWindowID?) -> AccessibilityWindowCandidate {
        Self.candidate(number, frame: nil)
    }

    /// A window placed by its frame only, its number unknown because the private lookup is missing or failed.
    static func framed(_ frame: CGRect) -> AccessibilityWindowCandidate {
        Self.candidate(nil, frame: frame)
    }

    /// The target frame with one point taken off one value at a time: the left, the top, the width and the
    /// height. Each is exactly one point from the target, which is the tolerance.
    static let onePointOff = [
        CGRect(x: 101, y: 200, width: 600, height: 400),
        CGRect(x: 100, y: 201, width: 600, height: 400),
        CGRect(x: 100, y: 200, width: 601, height: 400),
        CGRect(x: 100, y: 200, width: 600, height: 401)
    ]

    /// The target frame with 1.01 points taken off one value at a time, which is a hair past the tolerance.
    static let aHairPastTheTolerance = [
        CGRect(x: 101.01, y: 200, width: 600, height: 400),
        CGRect(x: 100, y: 201.01, width: 600, height: 400),
        CGRect(x: 100, y: 200, width: 601.01, height: 400),
        CGRect(x: 100, y: 200, width: 600, height: 401.01)
    ]

    /// A frame far from the target frame, in a corner of the screen the target never reaches.
    static let farFrame = CGRect(x: 1200, y: 900, width: 40, height: 40)

    /// Input: three windows of the app listed front to back, numbered 5, 7 and 9, none with a frame read, and
    /// the target number 7. Expected: the index 1. Why: the window number is the number the window list gave
    /// for the window the tap named, so it names that window exactly, and its place in the list is the window
    /// to raise.
    @Test("the window whose number is the target's is the window to raise")
    func exactNumberMatchGivesItsIndex() {
        let candidates = [Self.numbered(5), Self.numbered(Self.targetNumber), Self.numbered(9)]
        let index = MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: candidates)
        #expect(index == 1)
    }

    /// Input: a window in front with no number and a frame equal to the target frame, and behind it the
    /// window carrying the target number with a frame far away. Expected: the index 1, the numbered window.
    /// Why: a number says what a window is, where a frame only places it; when the system names the window,
    /// that answer beats any frame, however good.
    @Test("a window number beats a frame that fits the target")
    func numberBeatsAFittingFrame() {
        let guesser = Self.framed(Self.target)
        let named = Self.candidate(Self.targetNumber, frame: Self.farFrame)
        let windows = [guesser, named]
        let index = MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: windows)
        #expect(index == 1)
    }

    /// Input: two windows at one frame, 600 by 400 at (100, 200), numbered 5 in front and 7 behind, and the
    /// same two listed the other way round. Expected: the target number gives the window numbered 7, in
    /// either order, the number 5 gives the one numbered 5, and the number 9, which neither window has,
    /// gives nil. Why: windows can sit at one frame, so a frame cannot say which of them is the target, and
    /// a number no window carries matches no window.
    @Test("two windows at one frame are told apart by their numbers")
    func sameFrameWindowsAreToldApartByNumber() {
        let five = Self.candidate(5, frame: Self.target)
        let seven = Self.candidate(Self.targetNumber, frame: Self.target)
        let fiveFirst = [five, seven]
        let sevenFirst = [seven, five]
        let behind = MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: fiveFirst)
        #expect(behind == 1)
        let inFront = MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: sevenFirst)
        #expect(inFront == 0)
        #expect(MiniScreenWindowMatch.index(of: 5, bounds: Self.target, in: fiveFirst) == 0)
        #expect(MiniScreenWindowMatch.index(of: 9, bounds: Self.target, in: fiveFirst) == nil)
    }

    /// Input: the target frame with one point taken off one value, four frames in all, and a window with no
    /// number at that frame. Expected: the index 0 at every one. Why: the tolerance is one point, and the
    /// frame Accessibility reads can sit a point off the frame the window list gave for the same window.
    @Test("a frame one point off on any one value still matches", arguments: Self.onePointOff)
    func onePointOffOnOneValueStillMatches(offset: CGRect) {
        let windows = [Self.framed(offset)]
        let index = MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: windows)
        #expect(index == 0)
    }

    /// Input: the target frame with 1.01 points taken off one value, four frames in all. Expected: nil at
    /// every one. Why: 1.01 points is past the one point tolerance, so that window is a different window and
    /// raising it would raise the wrong window.
    @Test("a frame a hair past the tolerance matches nothing", arguments: Self.aHairPastTheTolerance)
    func aHairPastTheToleranceMatchesNothing(offset: CGRect) {
        let windows = [Self.framed(offset)]
        let index = MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: windows)
        #expect(index == nil)
    }

    /// Input: a window with no number at the target frame exactly, and at the target frame one point the
    /// other way, to (99, 199) 599 by 399. Expected: the index 0 both times. Why: the frame the window list
    /// gives and the frame Accessibility reads may differ on either side, and a window a point smaller is
    /// still the window the tap named.
    @Test("the frame matches exactly and one point off in the other direction")
    func frameMatchesExactlyAndOnePointTheOtherWay() {
        let exact = [Self.framed(Self.target)]
        #expect(MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: exact) == 0)
        let smaller = [Self.framed(CGRect(x: 99, y: 199, width: 599, height: 399))]
        #expect(MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: smaller) == 0)
    }

    /// Input: `MiniScreenWindowMatch.frameTolerance` alone. Expected: 1 point. Why: the tolerance is the rule's
    /// own constant, so a test that wrote 1 by hand would keep passing while the rule moved.
    @Test("the frame tolerance the rule states is one point")
    func theFrameToleranceIsOnePoint() {
        #expect(MiniScreenWindowMatch.frameTolerance == 1)
    }

    /// Input: two windows with no numbers at one frame that fits the target, then three windows of which
    /// only the second and the third fit, then two windows both carrying the target number. Expected: the
    /// lower index every time, 0, 1 and 0. Why: the list is front to back, so a tie goes to the window
    /// nearer the front, and two windows of the target number still mean the first of them.
    @Test("a tie goes to the window nearer the front")
    func aTieGoesToTheWindowNearerTheFront() {
        let tie = [Self.framed(Self.target), Self.framed(Self.target)]
        #expect(MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: tie) == 0)
        let twoMatching = [Self.framed(Self.farFrame), Self.framed(Self.target), Self.framed(Self.target)]
        #expect(MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: twoMatching) == 1)
        let twiceNamed = [
            Self.numbered(Self.targetNumber), Self.candidate(Self.targetNumber, frame: Self.target)
        ]
        let firstOfTwo = MiniScreenWindowMatch.index(
            of: Self.targetNumber, bounds: Self.target, in: twiceNamed)
        #expect(firstOfTwo == 0)
    }

    /// Input: a window numbered 9 whose frame is the target frame, and the target number 7. Expected: nil,
    /// and then the index 1 when a window with no number and a matching frame sits behind it. Why: a number
    /// the system gave says the window is another window, so no frame can make it the target; only a window
    /// whose number could not be read may match by its frame.
    @Test("a window with a known other number never matches by its frame")
    func aKnownOtherNumberNeverMatchesByFrame() {
        let other = [Self.candidate(9, frame: Self.target)]
        #expect(MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: other) == nil)
        let both = [Self.candidate(9, frame: Self.target), Self.framed(Self.target)]
        #expect(MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: both) == 1)
    }

    /// Input: a window with a number only, a window with a frame only, a window with neither, and the target
    /// number and frame. Expected: the numbered window answers its own number, the framed window answers a
    /// frame, and a window with neither never matches, so the window after it is found at its own index. Why:
    /// a window is either named by its number or placed by its frame, and a window the reads gave nothing for
    /// cannot be the target at all.
    @Test("a window matches by its number or by its frame, and one with neither never does")
    func aWindowMatchesByNumberOrByFrame() {
        let named = [Self.numbered(Self.targetNumber)]
        #expect(MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: named) == 0)
        let placed = [Self.framed(Self.target)]
        #expect(MiniScreenWindowMatch.index(of: 9, bounds: Self.target, in: placed) == 0)
        let bare = [AccessibilityWindowCandidate()]
        #expect(MiniScreenWindowMatch.index(of: 9, bounds: Self.target, in: bare) == nil)
        let lastOfFour = [
            Self.numbered(5), Self.framed(Self.farFrame), AccessibilityWindowCandidate(), Self.numbered(9)
        ]
        #expect(MiniScreenWindowMatch.index(of: 9, bounds: Self.target, in: lastOfFour) == 3)
    }

    /// Input: an empty list, then three windows numbered 11, 12 and 13 with frames far from the target.
    /// Expected: nil both times. Why: nothing the app holds is the window the tap named, so nothing may be
    /// raised rather than raise some other window of that app.
    @Test("nothing that matches gives nil, and so does an empty list")
    func nothingMatchingGivesNil() {
        let elsewhere = [
            Self.candidate(11, frame: CGRect(x: 0, y: 0, width: 20, height: 20)),
            Self.candidate(12, frame: CGRect(x: 0, y: 900, width: 30, height: 30)),
            Self.candidate(13, frame: Self.farFrame)
        ]
        let index = MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: elsewhere)
        #expect(index == nil)
        #expect(MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: []) == nil)
    }

    /// Input: bounds of a NaN width against a window with the same NaN frame and no number, a window at an
    /// infinite frame against infinite bounds, and a window whose frame has a NaN origin against ordinary
    /// bounds. Expected: nil at every one. Why: a frame no window can have is not the target, and a NaN or an
    /// infinite value never differs by so little, so the comparisons stay false and nothing is raised.
    @Test("a frame with a NaN or an infinite value matches nothing")
    func aNaNOrInfiniteFrameMatchesNothing() {
        let nanWidth = CGRect(x: 0, y: 0, width: CGFloat.nan, height: 10)
        let nanWindow = [Self.framed(nanWidth)]
        let ofNaNWidth = MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: nanWidth, in: nanWindow)
        #expect(ofNaNWidth == nil)
        let infinite = CGRect(x: CGFloat.infinity, y: 0, width: CGFloat.infinity, height: 10)
        let windows = [Self.framed(infinite)]
        #expect(MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: infinite, in: windows) == nil)
        let nanOrigin = [Self.framed(CGRect(x: CGFloat.nan, y: 200, width: 600, height: 400))]
        #expect(MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: nanOrigin) == nil)
    }

    /// Input: two windows with no numbers at one frame that fits the target, listed front to back and then
    /// back to front. Expected: the index 0 both times. Why: the rule takes the list as it comes and never
    /// sorts it, so a reversed list answers with its own first window, which was the second one before.
    @Test("the list is taken as it comes and is never sorted")
    func theListIsTakenAsItComes() {
        let front = Self.framed(Self.target)
        let back = Self.framed(Self.target)
        let frontToBack = [front, back]
        let backToFront = Array(frontToBack.reversed())
        let first = MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: frontToBack)
        #expect(first == 0)
        let second = MiniScreenWindowMatch.index(of: Self.targetNumber, bounds: Self.target, in: backToFront)
        #expect(second == 0)
    }
}
