import Foundation
import Pages
import Promises
import Words

/// What has to be known before someone is asked to leave an app open, and what "yes" does. Whoever
/// counts the unlocks makes it, once for each app.
public struct LeaveOpenAsk: Codable, Sendable, Equatable {
  public var times: Int
  public var weeks: Int
  public var yes: LockCommand
  /// The app it's about, for iPhone to draw and name.
  public var app: AppChoice?

  public init(times: Int, weeks: Int, yes: LockCommand, app: AppChoice? = nil) {
    (self.times, self.weeks, self.yes, self.app) = (times, weeks, yes, app)
  }
}

/// The same for locking on fewer nights. `late` holds weekdays as a calendar numbers them, 1 for
/// Sunday.
public struct FewerNightsAsk: Codable, Sendable, Equatable {
  public var weeks: Int
  public var late: [Int]
  public var yes: LockCommand

  public init(weeks: Int, late: [Int], yes: LockCommand) {
    (self.weeks, self.late, self.yes) = (weeks, late, yes)
  }
}

extension FactKey where Value == LeaveOpenAsk {
  public static var leaveOpen: Self { .init("lock.leaveOpen") }
}

extension FactKey where Value == FewerNightsAsk {
  public static var fewerNights: Self { .init("plan.fewerNights") }
}

extension Questions {
  static func leaveOpen(_ now: Snapshot, _ words: QuestionWords) -> Page {
    guard let ask = now.facts.value(.leaveOpen, at: now.now) else {
      return quiet(.askLeaveOpen, words)
    }
    return learnedPage(
      .askLeaveOpen, words.leaveOpen, words.unlockedFromIt(ask.times, weeks: ask.weeks),
      parts: [.appNames(shown: 1, more: nil, of: .chosen(ask.app ?? AppChoice()))],
      yes: words.leaveIt, no: words.keepLocked, words)
  }

  static func fewerNights(_ now: Snapshot, _ words: QuestionWords) -> Page {
    guard let ask = now.facts.value(.fewerNights, at: now.now) else {
      return quiet(.askFewerNights, words)
    }
    let days = words.nights(ask.late)
    return learnedPage(
      .askFewerNights, words.fewerNights, words.ranLate(days, weeks: ask.weeks), parts: [],
      yes: ask.late.count > 2 ? words.thoseNights : days, no: words.everyNight, words)
  }

  private static func learnedPage(
    _ id: PageID, _ title: Phrase, _ lead: Phrase, parts: [Part], yes: Phrase, no: Phrase,
    _ words: QuestionWords
  ) -> Page {
    Page(
      id, .above, wayOut: .close, title: title, lead: lead, parts: parts,
      // Yes means less is locked, so the filled button is the no.
      main: PageButton("keep", no, .main),
      others: [PageButton("yes", yes, .outline)])
  }
}
