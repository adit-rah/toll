#if DEBUG
  import Foundation
  import TollCore

  /// Nights told apart (D138): a week with Health's sleep on most nights, one night that didn't
  /// lock (four nights back) and one that locked with no sleep in Health (two back). On Your sleep
  /// on a Sunday, and on last night's card open.
  extension DemoScenario {
    var nightsMarked: Bool { [.sleepNightsMarked, .homeMorningMarked].contains(self) }
  }

  extension DemoFixture {
    mutating func markNights(_ scenario: DemoScenario, now: Date) {
      guard scenario.nightsMarked else { return }
      let calendar = Calendar.current
      func night(_ back: Int) -> Date? {
        calendar.date(byAdding: .day, value: -back, to: calendar.startOfDay(for: now))
      }
      func key(_ date: Date) -> Date {
        calendar.startOfDay(for: date.addingTimeInterval(-12 * 3600))
      }
      if let notLocked = night(4) {
        // Due at home and never started: only the morning's end is logged.
        log.removeAll { key($0.at) == notLocked && $0.blockOn }
        history.removeAll { $0.night == notLocked }
      }
      if let noSleep = night(2), let index = history.firstIndex(where: { $0.night == noSleep }) {
        history[index].slept = nil
      }
    }
  }
#endif
