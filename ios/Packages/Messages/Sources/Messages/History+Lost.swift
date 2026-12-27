import Foundation

/// What a damaged entry means. Losing one must never make the app say more, so whatever it may have
/// stopped stays stopped until they choose again.
extension History {
  /// Parts that can only be put right once there's a time to count from.
  enum Unsettled: String {
    /// What was said or put off today. Nothing more is said that day.
    case day
    case quiet, questions, started
  }

  /// The key in `held` that stands for every message.
  static let everything = "*"

  /// For a file that can't be read at all.
  public static var lost: History {
    var history = History()
    history.stopEverything()
    history.forgetAnswers()
    history.friendSound = false
    history.note(.day, .quiet, .questions, .started)
    return history
  }

  mutating func note(_ parts: Unsettled...) {
    unsettled = Set((unsettled ?? []) + parts.map(\.rawValue)).sorted()
  }

  /// Every switch there is in Settings. Turning one on there is choosing again.
  mutating func stopEverything() {
    off = Set(Recipe.OffSwitch.allCases).subtracting([.onlyiPhone])
  }

  /// One message's count is gone, so it may have been stopped. The lock's faults and the driving
  /// warning are never quieted, and one this version doesn't have says nothing anyway.
  mutating func stop(_ id: String) {
    guard let recipe = Recipe.all.first(where: { $0.id == id }),
      Messenger.takesFewer(recipe.topics)
    else { return }
    kinds[id] = Kind()
    kinds[id]?.fewer = Numbers.stopsAfterFewer
  }

  mutating func forgetAnswers() {
    let once = Recipe.all.filter { $0.surfaces.contains(.question) && $0.everyDays == nil }
    answeredQuestions.formUnion(once.map(\.id))
  }

  /// Turns what was noted into dates, the first time there's a time to count from.
  mutating func settleLost(at now: Date, calendar: Calendar) {
    for part in (unsettled ?? []).compactMap(Unsettled.init) {
      func days(_ count: Int) -> Date? {
        calendar.date(byAdding: .day, value: count, to: calendar.startOfDay(for: now))
      }
      switch part {
      case .day: held[Self.everything] = now
      case .quiet: quietUntil = days(Numbers.quietDays + 1)
      case .questions: questionsQuietUntil = days(Numbers.questionQuietDays)
      case .started: started = Context.date(of: now, calendar)
      }
    }
    unsettled = nil
  }
}
