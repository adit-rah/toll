import Foundation

/// The week's lock, said before the night it applies (D135): Monday's card when a buffer changed,
/// the week's start card when personal timing holds one away from the person's own, and Settings ›
/// Sleep's row for the week. Each gives the minutes the lock really starts before sleep, the time
/// it starts tonight, the week's nights and why, so the minutes and the time always agree.
public struct WeekLock: Equatable, Sendable {
  public var title: String
  public var detail: String

  public init(title: String, detail: String) {
    self.title = title
    self.detail = detail
  }

  /// The start personal timing holds away from the person's own, if any.
  static func held(_ state: DuskState) -> Timing.Hold? {
    guard state.timing.on, let hold = state.timing.inForce, hold.offset != 0 else { return nil }
    return hold
  }

  /// Personal timing's week card is due: a start away from the person's own, not answered, from
  /// its draw until noon after its first night.
  static func timingWeekDue(_ state: DuskState, now: Date, calendar: Calendar) -> Bool {
    guard let hold = held(state), !state.dismissed(.timingWeek),
      let first = night(hold.start, calendar: calendar)
    else { return false }
    let today = nightKey(now, calendar)
    return first == today || calendar.date(byAdding: .day, value: 1, to: today) == first
  }

  /// Monday's card: the buffers' change, with a held start's reason when there is one.
  static func mondayCard(
    _ state: DuskState, now: Date, calendar: Calendar, insight: ModelReading.Insight?
  ) -> (lock: WeekLock, changes: [Gap.Change])? {
    let changes = GapRules.changes(state).compactMap { side in
      state[side].change.map { (side, $0) }
    }
    guard let week = changes.first?.1.week else { return nil }
    let hold = held(state)
    let before = changes.first { $0.0 == .before }?.1
    let after = changes.first { $0.0 == .after }?.1
    let moved = before != nil || hold != nil
    let title =
      switch (moved, after) {
      case (true, let after?): Copy.Gap.bothWeekCard(before: state.lead, after: after.to)
      case (true, nil): Copy.Gap.weekCard(state.lead)
      case (false, let after?): Copy.Gap.afterWeekCard(after.to)
      case (false, nil): Copy.Gap.weekCard(state.lead)
      }
    var parts = [dates(from: week, calendar: calendar)]
    if moved, let time = tonight(state, now: now, calendar: calendar) { parts.append(time) }
    let grewBefore = before.flatMap { $0.grew ? $0.from : nil }
    let grewAfter = after.flatMap { $0.grew ? $0.from : nil }
    if let hold {
      parts.append(reason(hold, insight: insight))
      // The title's minutes are the lock's: the buffer is said apart, as the person's own time.
      if before != nil { parts.append(Copy.Gap.ownTime(state.gap.minutes, upFrom: grewBefore)) }
      if let grewAfter { parts.append(Copy.Gap.afterUpFrom(grewAfter)) }
    } else {
      // An ease says only the new numbers (D65).
      switch (grewBefore, grewAfter) {
      case (let b?, let a?): parts.append(Copy.Gap.upFromBoth(b, a))
      case (let b?, nil): parts.append(Copy.Gap.upFrom(b))
      case (nil, let a?): parts.append(Copy.Gap.upFrom(a))
      case (nil, nil): break
      }
    }
    return (
      WeekLock(title: title, detail: parts.joined(separator: Copy.middleDot)), changes.map(\.1)
    )
  }

  /// The week's start card: the lock's minutes, tonight's time, its nights to Sunday, and why.
  static func timingCard(
    _ state: DuskState, now: Date, calendar: Calendar, insight: ModelReading.Insight?
  ) -> WeekLock? {
    guard let hold = held(state), let first = night(hold.start, calendar: calendar) else {
      return nil
    }
    let parts = [
      dates(from: first, calendar: calendar), tonight(state, now: now, calendar: calendar),
      reason(hold, insight: insight),
    ]
    return WeekLock(
      title: Copy.Gap.weekCard(state.lead),
      detail: parts.compactMap { $0 }.joined(separator: Copy.middleDot))
  }

  /// Settings › Sleep's row for the week: this week's lock, what changed it, and the change still
  /// to come if the weeks go well. Nil when there's none of these: a fixed buffer before sleep, or
  /// one at its target, with no start held and no change this week.
  public init?(
    settings state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults,
    insight: ModelReading.Insight? = nil
  ) {
    let hold = Self.held(state)
    let week = UnlockSupply.week(containing: now, calendar: calendar, config: config.lock)
    let change = state.gap.change.flatMap { $0.week == week ? $0 : nil }
    let grew = change.flatMap { $0.grew ? $0.from : nil }
    let coming = Self.coming(state, week: week, calendar: calendar, config: config)
    guard hold != nil || change != nil || coming != nil else { return nil }
    var parts = [Self.dates(from: week, calendar: calendar)]
    if let hold {
      parts.append(Self.reason(hold, insight: insight))
      parts.append(Copy.Gap.ownTime(state.gap.minutes, upFrom: grew))
    } else if let grew {
      parts.append(Copy.Gap.upFrom(grew))
    }
    if let coming { parts.append(coming) }
    self.init(
      title: Copy.Gap.weekCard(state.lead), detail: parts.joined(separator: Copy.middleDot))
  }

  /// When the buffer before sleep would next grow if every week from now is calm: the rule as
  /// Monday runs it, an ease's two calm weeks and Screen Time's freeze included.
  static func coming(
    _ state: DuskState, week: Date, calendar: Calendar, config: TollConfig
  ) -> String? {
    var gap = state.gap
    // Monday judges it only while growing, a growing setting held for the night's end included.
    switch gap.pending {
    case .fixed: return nil
    case .grows: break
    case nil: guard gap.mode == .grows else { return nil }
    }
    gap.minutes = gap.upcoming
    gap.mode = .grows
    let start = gap.minutes
    var monday = week
    for weeks in 1...(config.gap.smoothAfterEase + config.gap.offFreezeWeeks) {
      guard let next = calendar.date(byAdding: .day, value: 7, to: monday) else { return nil }
      var calm = Gap.Tally(week: monday)
      for day in 0..<config.gap.smoothMinNights {
        calendar.date(byAdding: .day, value: day, to: monday).map { _ = calm.nights.insert($0) }
      }
      gap.minutes = gap.judge(
        calm, week: next, calendar: calendar, config: config, step: config.gap.step)
      if gap.minutes > start {
        return Copy.Gap.canGrow(
          gap.minutes, from: Copy.Sky.night(next, calendar: calendar), weeks: weeks)
      }
      monday = next
    }
    return nil
  }

  /// The week's nights from `first` to its Sunday.
  static func dates(from first: Date, calendar: Calendar) -> String {
    let toSunday = (8 - calendar.component(.weekday, from: first)) % 7
    let last = calendar.date(byAdding: .day, value: toSunday, to: first) ?? first
    return Copy.Gap.dates(first, last, calendar: calendar)
  }

  /// "10:00 pm tonight": the next lock, by the hours in force. Nil while the night's lock is on.
  static func tonight(_ state: DuskState, now: Date, calendar: Calendar) -> String? {
    TimingRules.next(state, now: now, calendar: calendar).map {
      Copy.Gap.tonightAt(Copy.time($0.start, in: calendar))
    }
  }

  static func reason(_ hold: Timing.Hold, insight: ModelReading.Insight?) -> String {
    let found = hold.settled && insight?.supports(hold.offset) == true
    return Copy.Timing.weekReason(hold.offset, found: found)
  }

  /// A night record's key, "yyyy-MM-dd", as the night's key date.
  static func night(_ key: String, calendar: Calendar) -> Date? {
    let parts = key.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
  }
}
