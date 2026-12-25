import Foundation

/// A notification Dusk hands iOS beside the heads-ups: nights off now using free nights (D146),
/// and Monthly not checked as its grace runs out (D163). An identifier, a time and its words.
public struct LocalNotice: Hashable, Sendable {
  /// Pending notifications are named with their kind's prefix and the time in seconds since 1970.
  public static let prefix = "skips-"

  public var at: Date
  public var title: String
  public var body: String
  public var kind: String

  public var identifier: String { kind + String(Int(at.timeIntervalSince1970)) }

  public init(at: Date, title: String, body: String, kind: String = LocalNotice.prefix) {
    self.at = at
    self.title = title
    self.body = body
    self.kind = kind
  }

  /// Every notice due to iOS beside the heads-ups, from the app and from the monitor's weekly
  /// replan alike, since handing iOS a plan replaces everything pending.
  public static func all(
    _ state: DuskState, permission: NotificationPermission, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> [LocalNotice] {
    SkipRules.notices(state, permission: permission, now: now, calendar: calendar, config: config)
      + SubscriptionNotice.notices(
        state, permission: permission, now: now, calendar: calendar, config: config)
  }
}

/// Saying when nights off start using free nights (D146, from D141's cap): how many skips are
/// left on the turn-off sheet, a line on Tonight once they're used up while off, and one
/// notification on the day they run out. Only while the free nights run.
public enum SkipRules {
  /// Nights off the free nights may still skip by `now`; nil once bought, over or before setup.
  public static func left(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> Int? {
    guard state.trial.counting, let start = state.trial.start,
      let sleep = state.sleepBlock?.schedule
    else { return nil }
    let skipped = Trial.nights(
      after: start, through: now, sleep: sleep, off: state.offs, skipped: state.trial.skipped,
      calendar: calendar, config: config
    ).skipped.count
    return max(0, config.trial.skips - skipped)
  }

  /// Free nights not used by `now`.
  static func freeLeft(_ state: DuskState, now: Date, calendar: Calendar, config: TollConfig)
    -> Int
  {
    guard let start = state.trial.start else { return config.trial.nights }
    let used = Trial.nightsEnded(
      since: start, now: now, sleep: state.sleepBlock?.schedule, calendar: calendar,
      off: state.offs, skipped: state.trial.skipped, config: config)
    return max(0, config.trial.nights - used)
  }

  /// The sheet's line for a length, in the free nights: how many skips are left when the length
  /// would go past them, else the cap. Nil once bought or over.
  public static func sheetLine(
    _ length: DuskOff.Length, _ state: DuskState, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> String? {
    guard let left = left(state, now: now, calendar: calendar, config: config) else { return nil }
    let until = TurnOffRules.until(length, state, now: now, calendar: calendar, config: config.lock)
    let nights = until.map { nightsOff(state, from: now, to: $0, calendar: calendar) }
    if let nights, nights <= left { return Copy.TurnOff.freeNights(left) }
    return Copy.TurnOff.skipsLeft(left)
  }

  /// Beds of the night's block in [from, to): nights a turn off for that span would cover.
  static func nightsOff(_ state: DuskState, from: Date, to: Date, calendar: Calendar) -> Int {
    guard let schedule = state.sleepBlock?.schedule else { return 0 }
    var count = 0
    var cursor = from.addingTimeInterval(-1)
    while let bed = schedule.nextStart(after: cursor, calendar: calendar), bed < to {
      count += 1
      cursor = bed
    }
    return count
  }

  /// Tonight's line while off, once the skips are used up: nights off now use free nights, and
  /// how many are left. Nil otherwise.
  public static func tonightLine(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> String? {
    guard state.off(at: now) != nil,
      left(state, now: now, calendar: calendar, config: config) == 0
    else { return nil }
    return Copy.TurnOff.skipsUsed(freeLeft(state, now: now, calendar: calendar, config: config))
  }

  /// When the skips run out under the turn off in force: `trial.skipWarningHour` on the day the last
  /// skipped night ends (or its end, if later), when the night after it is off too and so uses a
  /// free night. Nil when they don't, or once said.
  static func runsOut(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig
  ) -> Date? {
    guard state.trial.counting, state.trial.warned == nil, let off = state.offs.inForce,
      let start = state.trial.start, let sleep = state.sleepBlock?.schedule,
      let limit = calendar.date(
        byAdding: .day, value: 7 * (config.trial.skips + 2), to: max(now, start))
    else { return nil }
    let nights = Trial.nights(
      after: start, through: limit, sleep: sleep, off: state.offs, skipped: state.trial.skipped,
      calendar: calendar, config: config)
    guard nights.skipped.count == config.trial.skips, let last = nights.skipped.last,
      let next = nights.used.first(where: { $0.at > last.at }),
      let bed = sleep.occurrence(containing: next.at.addingTimeInterval(-1), calendar: calendar),
      off.covers(bed.start),
      let hour = calendar.date(
        bySettingHour: config.trial.skipWarningHour, minute: 0, second: 0, of: last.at)
    else { return nil }
    return max(hour, last.at)
  }

  /// The notice to hand iOS beside the heads-ups: once, in the free nights, with notifications
  /// allowed, while it's still to come.
  public static func notices(
    _ state: DuskState, permission: NotificationPermission, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> [LocalNotice] {
    guard permission == .allowed,
      let at = runsOut(state, now: now, calendar: calendar, config: config), at > now
    else { return [] }
    return [
      LocalNotice(
        at: at, title: Copy.TurnOff.noticeTitle,
        body: Copy.TurnOff.noticeBody(
          freeLeft(state, now: at, calendar: calendar, config: config)))
    ]
  }

  /// Every reconcile: once its time has passed, the notice is kept as said, so it never comes
  /// twice, whatever the clock or the turn offs do after.
  static func mark(_ state: inout DuskState, now: Date, calendar: Calendar, config: TollConfig) {
    guard let at = runsOut(state, now: now, calendar: calendar, config: config), at <= now
    else { return }
    state.trial.warned = at
  }
}
