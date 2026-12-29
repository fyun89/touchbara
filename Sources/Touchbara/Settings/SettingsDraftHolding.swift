import AppKit

/// What leaving a tab has to ask about: whether the tab holds a change of the user that has not been applied, how
/// that change is applied, and how it is thrown away. The Appearance tab edits a draft, so it is the first
/// holder, and the question of an unapplied draft is one rule for every tab that holds one. The General
/// tab holds the apps list's changes, which Save writes, so it is the second. A holder is a class, since the tabs that
/// hold a draft are view controllers the window keeps.
protocol SettingsDraftHolding: AnyObject {
    /// True while the draft differs from the look the app has applied, so leaving the tab has to ask first.
    var hasUnappliedDraft: Bool { get }

    /// Applies the draft, and answers true when the draft is clean afterwards, so leaving may go on. A change the
    /// app refuses leaves the draft dirty, the answer is false, and the user stays where they are.
    func applyDraft() -> Bool

    /// Throws the pending change away: the draft is back to the look the app has applied and clean again, so
    /// leaving goes on without another question.
    func discardDraft()

    /// The line the tab showed under its buttons after the last apply, or nil. After an apply that left the draft
    /// dirty it is the reason the app refused it.
    var lastApplyLine: String? { get }

    /// The words of the question this holder asks when it holds a change and the user leaves its tab or quits.
    var leaveQuestion: SettingsLeaveQuestion { get }
}

/// The words of the question about a holder's change: the headline, the line below it, and the first button, which puts
/// the change in place and answers Return.
struct SettingsLeaveQuestion: Equatable {
    /// The headline of the question, such as "Apply the appearance changes?".
    let title: String
    /// The line below the headline.
    let body: String
    /// The first button: "Apply" for a look and "Save" for a list.
    let firstButton: String
}

/// The Appearance tab answers the question every tab that holds a draft is asked. Its members already live on the
/// class, except the words of its question, which this extension gives, so the tabs and the window can ask it without
/// naming the class.
extension AppearanceSettingsViewController: SettingsDraftHolding {
    /// The question of an unapplied look: "Apply the appearance changes?", with "Apply" first.
    var leaveQuestion: SettingsLeaveQuestion {
        SettingsLeaveQuestion(
            title: LeaveAlertWords.appearanceTitle, body: LeaveAlertWords.appearanceBody, firstButton: "Apply"
        )
    }
}
