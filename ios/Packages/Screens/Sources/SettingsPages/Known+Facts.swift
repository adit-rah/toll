import Foundation
import Promises
import Words

/// The names the parts that make these facts have for them.
extension FactKey where Value == TimeOfDay {
  static var leavesHome: Self { .init("leaves.weekday") }
  static var firstStartTomorrow: Self { .init("tomorrow.firstStart") }
}
extension FactKey where Value == Bool {
  static var leavingChanges: Self { .init("leaves.changes") }
  static var drinksCoffeeLate: Self { .init("coffee.late") }
  static var naps: Self { .init("naps") }
  static var weekendsAreTheirs: Self { .init("weekends.theirs") }
  static var beenOutside: Self { .init("outside.today") }
  static var testRunning: Self { .init("test.running") }
  static var opensCurtains: Self { .init("plan.opensCurtains") }
  static var sleepSettled: Self { .init("asleep.settled") }
}
extension FactKey where Value == Int {
  static var nightsRanLater: Self { .init("recent.ranLater") }
  static var weekendLaterMinutes: Self { .init("weekend.later") }
  static var nightsKnown: Self { .init("nights.known") }
  static var weeknightSleepMinutes: Self { .init("sleep.weeknight.minutes") }
}

extension Snapshot {
  func known<V>(_ key: FactKey<V>) -> V? { facts.value(key, at: now) }

  /// The days a calendar numbers so, 1 for Sunday.
  func weekdays(_ numbers: [Int]) -> Phrase {
    let week = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: now) }
    return numbers.sorted().compactMap { number in
      week.first { calendar.component(.weekday, from: $0) == number }
        .map { Format.weekday($0, in: calendar) }
    }.joined(separator: ", ").phrase
  }

  /// An answer that's left only in the plan.
  func planHolds(_ question: PlanQuestion) -> [String]? {
    switch question {
    case .wantsMore: known(.wantsMoreSleep).map { [$0 ? "yes" : "no"] }
    case .outside: known(.opensCurtains) == true ? ["no"] : nil
    default: nil
    }
  }

  func answers(_ question: PlanQuestion) -> [String]? {
    own[.told]?[question.rawValue].flatMap { $0.isEmpty ? nil : $0 }
  }
}
