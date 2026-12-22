import Foundation

/// iOS's answer about notifications, as the app last read it. Only the heads-up uses it (D68).
public enum NotificationPermission: String, Codable, Hashable, Sendable {
  case notAsked, allowed, denied
}

/// The one notification Dusk sends (D68, #104): "Apps lock in 20 min", before a night that will
/// block. It comes before the lock, which starts the gap before bed (D76). Nothing else is ever
/// notified.
public struct HeadsUp: Hashable, Sendable {
  /// When it arrives: the lead before the night's start.
  public var at: Date
  public var start: Date
  public var end: Date
  public var title: String
  /// The night as moon start – end sun puts it, in words: "10:30 pm – 7:00 am".
  public var body: String

  /// The nights ahead whose heads-up is still to come, oldest first, as the app should schedule them
  /// now. None unless the person chose it and iOS allows it (D132), and none while the night waits
  /// for home and the phone is away, since nothing would lock: a region event plans again. Then
  /// `nights`.
  public static func schedule(
    _ state: DuskState, screenTime: Bool, permission: NotificationPermission, now: Date,
    calendar: Calendar, config: TollConfig = .defaults
  ) -> [HeadsUp] {
    guard state.headsUp == true, permission == .allowed, atHome(state, now: now) else { return [] }
    return nights(state, screenTime: screenTime, now: now, calendar: calendar, config: config)
  }

  /// The heads-ups the night's block would get, whatever the switch and the permission say: Tonight's
  /// card shows the first one's time while it asks (#104). A night whose heads-up time has passed
  /// gets no second one when its lock moves later (D132).
  public static func nights(
    _ state: DuskState, screenTime: Bool, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> [HeadsUp] {
    let warned = warned(state, now: now)
    return planned(state, screenTime: screenTime, now: now, calendar: calendar, config: config)
      .filter { headsUp in warned.map { nightKey(headsUp.start, calendar) > $0 } ?? true }
  }

  static func planned(
    _ state: DuskState, screenTime: Bool, now: Date, calendar: Calendar, config: TollConfig
  ) -> [HeadsUp] {
    guard state.setupFinishedAt != nil, var sleep = state.sleepBlock else { return [] }
    // A held edit (B-3) applies when tonight's night ends, so every night after it runs on its hours.
    let tonightEnds = state.runtime.active[sleep.id]
    if case .save(let draft) = state.pending[sleep.id] { sleep = draft }
    guard sleep.isOn else { return [] }
    // Every night after now uses the gap as it will be: a change held through tonight counts.
    let plan = nights(
      sleep.schedule.locking(before: state.gap.upcoming, after: state.after.upcoming),
      trial: state.trial, screenTime: screenTime,
      now: now, after: tonightEnds,
      calendar: calendar, config: config, off: state.offs)
    // Personal timing's start runs to the end of its week (D99); the nights after use the plan.
    guard let hold = state.timing.inForce, let week = Timing.week(hold.start),
      Timing.allowed(before: state.gap.upcoming, config: config).contains(hold.offset)
    else { return moved(plan, state, calendar: calendar) { _ in state.gap.upcoming } }
    let held = nights(
      sleep.schedule.locking(
        before: max(0, state.gap.upcoming - hold.offset), after: state.after.upcoming),
      trial: state.trial, screenTime: screenTime, now: now, after: tonightEnds,
      calendar: calendar, config: config, off: state.offs)
    func inHold(_ headsUp: HeadsUp) -> Bool {
      Timing.week(NightRecordLine.key(nightKey(headsUp.start, calendar), calendar: calendar))
        == week
    }
    let all = Array(
      (held.filter(inHold) + plan.filter { !inHold($0) }).sorted { $0.at < $1.at }
        .prefix(config.headsUp.nightsAhead))
    return moved(all, state, calendar: calendar) {
      inHold($0) ? max(0, state.gap.upcoming - hold.offset) : state.gap.upcoming
    }
  }

  /// A night whose lock moved from the night before, by the weekly rule, the week's start or the
  /// person, says so after its times (D135): "10:00 pm – 7:15 am · 45 min before sleep, was 30".
  /// The night before is the heads-up before it, or what the night ran with.
  static func moved(
    _ nights: [HeadsUp], _ state: DuskState, calendar: Calendar, lead: (HeadsUp) -> Int
  ) -> [HeadsUp] {
    var previous: (night: Date, lead: Int)?
    return nights.map { headsUp in
      var headsUp = headsUp
      let night = nightKey(headsUp.start, calendar)
      let minutes = lead(headsUp)
      if let before = calendar.date(byAdding: .day, value: -1, to: night) {
        let was =
          previous.flatMap { $0.night == before ? $0.lead : nil }
          ?? state.lead(forNight: before, calendar: calendar)
        if was != minutes { headsUp.body += Copy.middleDot + Copy.HeadsUp.moved(minutes, was: was) }
      }
      previous = (night, minutes)
      return headsUp
    }
  }

  /// The rule: the next `nightsAhead` nights of `schedule` that start after `after` (or now), each
  /// with its heads-up the lead before it. A night whose heads-up time has passed gets none rather
  /// than a late one. None while Screen Time is off, and none for a night after the free nights
  /// unless it's bought (P-2), since nothing would block then. None for a night that starts while
  /// Dusk is turned off (D141); the nights after it are planned as if it weren't there, so a week
  /// off is followed by its heads-ups with Dusk closed.
  public static func nights(
    _ schedule: WeeklySchedule, trial: TrialState, screenTime: Bool, now: Date, after: Date? = nil,
    calendar: Calendar, config: TollConfig = .defaults, off: [DuskOff] = []
  ) -> [HeadsUp] {
    guard screenTime else { return [] }
    let lead = TimeInterval(config.headsUp.leadMinutes * 60)
    var result: [HeadsUp] = []
    var cursor = max(now, after ?? now)
    var (looked, skipped) = (0, 0)
    while looked < config.headsUp.nightsAhead, skipped <= 2 * config.off.weekNights {
      guard let start = schedule.nextStart(after: cursor, calendar: calendar),
        let night = schedule.occurrence(containing: start, calendar: calendar)
      else { break }
      cursor = start
      if off.covers(start) {
        skipped += 1
        continue
      }
      looked += 1
      guard
        entitled(trial, at: start, schedule: schedule, calendar: calendar, config: config, off: off)
      else { break }
      let at = start.addingTimeInterval(-lead)
      guard at > now else { continue }
      result.append(
        HeadsUp(
          at: at, start: start, end: night.end,
          title: Copy.HeadsUp.title(minutes: config.headsUp.leadMinutes),
          body: Copy.HeadsUp.body(
            start: Copy.time(start, in: calendar), end: Copy.time(night.end, in: calendar))))
    }
    return result
  }

  /// Whether a night starting then will block: bought, Monthly letting nights lock then (D163), or
  /// one of the free nights (P-2). Nights are counted by their ends, so a free night is one that
  /// starts before the free nights' last end.
  static func entitled(
    _ trial: TrialState, at start: Date, schedule: WeeklySchedule, calendar: Calendar,
    config: TollConfig, off: [DuskOff] = []
  ) -> Bool {
    if trial.paid(at: start, config: config) { return true }
    guard let since = trial.start else { return trial.entitled }
    return Trial.night(
      since: since, now: start, sleep: schedule, calendar: calendar, config: config, off: off,
      skipped: trial.skipped)
      != nil
  }
}
