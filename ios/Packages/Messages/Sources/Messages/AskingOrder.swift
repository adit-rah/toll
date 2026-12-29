import Foundation
import Promises

/// The one place that decides whether a new question may be asked now: one for a permission, or for
/// something about them they haven't been asked. Safety, Sunday, last night, tonight's offers, the
/// lock's faults and what they open themselves don't pass through here.
enum AskingOrder {
  static let permissions: Set<String> = [
    "ask-calendar", "ask-apple-health", "ask-notifications",
  ]
  static let all: Set<String> = permissions.union([
    "ask-coffee", "ask-wakes", "ask-outside", "ask-leaving", "ask-unlockedOften", "ask-start-early",
    "ask-healthSigns", "ask-justTheLock", "ask-wantsMore",
  ])

  /// They've been told that nothing is asked.
  static let promisedQuiet: Situation = [.hardTime, .ill, .newBaby, .ramadan]

  /// What the rule is told about today.
  struct Today {
    var day: Night
    var calendar: Calendar
    var isNight: Bool
    var situation: Situation
    /// Nights they've had the lock for.
    var nightsLocked: Int
    /// The last night they called bad.
    var badNight: Night?
  }

  static func allows(_ id: String, _ asked: [String: History.Asked], _ today: Today) -> Bool {
    guard all.contains(id) else { return true }
    let day = today.day
    func isPast(_ days: Int, since: Night) -> Bool {
      day >= since.adding(days, in: today.calendar)
    }
    guard !today.isNight, today.nightsLocked >= Numbers.nightsBeforeNewQuestion,
      today.situation.isDisjoint(with: promisedQuiet),
      today.badNight.map({ isPast(2, since: $0) }) ?? true
    else { return false }
    let own = asked[id] ?? .init()
    // It's the day's one already, until they say no.
    if own.days.last == day { return own.no != day }
    // A no, or ignored twice: once more, long after, and never again.
    if let stopped = own.no ?? (own.days.count >= 2 ? own.days[1] : nil) {
      if own.days.contains(where: { $0 > stopped }) { return false }
      if !isPast(Numbers.noNewQuestionDays, since: stopped) { return false }
    }
    let last = asked.compactMap { id, one in one.days.last.map { (day: $0, id: id) } }
      .max { $0.day < $1.day }
    guard let last else { return true }
    if !isPast(Numbers.daysBetweenNewQuestions, since: last.day) { return false }
    return !permissions.contains(id) || !permissions.contains(last.id)
      || isPast(Numbers.daysBetweenPermissions, since: last.day)
  }
}

extension History {
  mutating func noteAsked(_ id: String, on day: Night) {
    guard AskingOrder.all.contains(id), asked[id]?.days.last != day else { return }
    asked[id, default: .init()].days.append(day)
  }

  mutating func noteNo(_ id: String, on day: Night) {
    guard AskingOrder.all.contains(id), asked[id]?.no == nil else { return }
    asked[id, default: .init()].no = day
  }
}
