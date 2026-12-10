#if DEBUG
  import Foundation
  import TollCore

  /// Dusk turned off (D141): an hour ago, for a week, and until turned on.
  extension DemoFixture {
    mutating func turnedOff(_ scenario: DemoScenario, now: Date) {
      let since = now.addingTimeInterval(-3600)
      switch scenario {
      case .homeOffWeek:
        state.offs = [
          DuskOff(
            since: since,
            until: TurnOffRules.until(.week, state, now: since, calendar: .current))
        ]
      case .homeOffIndefinite:
        state.offs = [DuskOff(since: since, until: nil)]
      case .settingsTurnOffSkips:
        skipped(4, now: now)
      case .homeOffSkipsUsed:
        skipped(7, now: now)
        state.offs = [DuskOff(since: since, until: nil)]
      default:
        break
      }
    }

    /// The free nights started ten days ago, their first `count` nights skipped (D146).
    mutating func skipped(_ count: Int, now: Date) {
      let calendar = Calendar.current
      guard let start = calendar.date(byAdding: .day, value: -10, to: now) else { return }
      state.setupFinishedAt = start
      state.trial.start = start
      state.trial.purchased = false
      state.trial.skipped = Set(
        (0..<count).compactMap { day in
          calendar.date(byAdding: .day, value: day, to: start).map {
            NightLedger.key(calendar.startOfDay(for: $0), calendar: calendar)
          }
        })
    }
  }
#endif
