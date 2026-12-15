import Foundation

extension Flows {
  /// #2, personal timing (D65, D107, #171): offered once, after the first week, to a person who
  /// chose Apple Health and whose Health has recent sleep (D135), since the model learns only from
  /// Health's sleep. Off until they say yes; put off for good, it stays off, and Settings › Sleep
  /// keeps the switch.
  public static let timing = OneTimeFlow(
    id: "personal-timing", version: 1,
    applies: { $0.setupFinishedAt != nil && $0.health && !$0.timing.on },
    ready: { state, at in
      // The first week's last morning is the free nights' last too: that morning's one decision
      // is the purchase (or, bought, the week's landmark), so the offer waits for the next day.
      guard
        let week = weekEnded(state, now: at.now, calendar: at.calendar, config: at.config),
        !at.calendar.isDate(week, inSameDayAs: at.now)
      else { return false }
      return TimingRules.hasSleep(
        at.history, now: at.now, calendar: at.calendar, config: at.config)
    },
    defaults: { _ in [] })

  /// The night's hours that have ended since setup, however each went: a week lived with their
  /// own time before they're asked to let it move.
  static func nightsEnded(_ state: DuskState, now: Date, calendar: Calendar) -> Int {
    endsSinceSetup(state, now: now, calendar: calendar).count
  }

  /// When the `timing.offerAfterNights`th night since setup ended; nil until it has.
  static func weekEnded(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig
  ) -> Date? {
    let nights = config.timing.offerAfterNights
    guard nights > 0 else { return nil }
    // Every week has a night, so the one asked for usually ends within that many weeks and a day:
    // no need to list a year of nights, a calendar search each, at every draw of Tonight (D158).
    // A week's only night can be skipped by a clock change; then the whole list decides.
    let reach = state.setupFinishedAt.flatMap {
      calendar.date(byAdding: .day, value: 7 * nights + 2, to: $0)
    }
    var ends = endsSinceSetup(state, now: min(now, reach ?? now), calendar: calendar)
    if ends.count < nights, let reach, reach < now {
      ends = endsSinceSetup(state, now: now, calendar: calendar)
    }
    return ends.count >= nights ? ends[nights - 1] : nil
  }

  private static func endsSinceSetup(_ state: DuskState, now: Date, calendar: Calendar) -> [Date] {
    guard let setup = state.setupFinishedAt, let schedule = state.sleepBlock?.schedule else {
      return []
    }
    return schedule.ends(after: setup, through: now, calendar: calendar)
  }
}
