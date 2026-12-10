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
      default:
        break
      }
    }
  }
#endif
