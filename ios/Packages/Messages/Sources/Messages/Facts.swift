import Foundation
import Promises

/// What some messages need to know that other parts find out. A fact nobody has set keeps its
/// message quiet.
extension FactKey where Value == Bool {
  public static var drinksCoffeeLate: Self { .init("coffee.late") }
  public static var naps: Self { .init("naps") }
  /// Ends that day.
  public static var beenOutside: Self { .init("outside.today") }
  public static var weekendsAreTheirs: Self { .init("weekends.theirs") }
  public static var testRunning: Self { .init("test.running") }
  public static var leavingChanges: Self { .init("leaves.changes") }
  /// The health question has been answered or skipped. A "yes" or a skip is `healthCaution`.
  public static var healthAnswered: Self { .init("health.answered") }
  public static var fallsAsleepInDay: Self { .init("health.sleepyByDay") }
}

extension FactKey where Value == TimeOfDay {
  public static var leavesHome: Self { .init("leaves.weekday") }
  /// The first timed event tomorrow. It ends that evening.
  public static var firstStartTomorrow: Self { .init("tomorrow.firstStart") }
}

extension FactKey where Value == Int {
  public static var nightsRanLater: Self { .init("recent.ranLater") }
  public static var weekendLaterMinutes: Self { .init("weekend.later") }
  public static var nightsKnown: Self { .init("nights.known") }
  /// How long they usually sleep on weeknights.
  public static var weeknightSleepMinutes: Self { .init("sleep.weeknight.minutes") }
}

extension FactKey where Value == Night {
  /// The night whose morning matters: a second alarm rings.
  public static var bigDay: Self { .init("big.day") }
}
