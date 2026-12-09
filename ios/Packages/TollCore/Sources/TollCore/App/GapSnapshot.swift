import Foundation

/// Settings › Sleep (D76, #144): one buffer as the person last chose it, a change held through
/// tonight included (B-3).
public struct BeforeBed: Equatable, Sendable {
  public var side: Gap.Side
  /// What the sheet opens on.
  public var setting: Gap.Setting
  /// What growing aims for.
  public var target: Int
  /// "Grows with you · now 30 min · next 45", or "Fixed · 30 min".
  public var detail: String
  /// A change waits for tonight's night to end.
  public var held: Bool
  /// The night's block is on: a change now applies from tomorrow night (B-3).
  public var nightOn: Bool

  public init(state: DuskState, side: Gap.Side = .before, config: TollConfig = .defaults) {
    self.side = side
    let gap = state[side]
    held = gap.pending != nil
    nightOn = state.sleepBlock.map { state.runtime.active[$0.id] != nil } ?? false
    setting = gap.pending ?? gap.setting
    // A target from before D135 may be past what growing reaches.
    target = min(gap.target, config.limits(side).growsUpTo)
    switch setting {
    case .grows(let minutes):
      var gap = gap
      gap.minutes = minutes
      gap.mode = .grows
      detail = Copy.Gap.growsDetail(minutes, next: gap.next(config.limits(side).step))
    case .fixed(let minutes):
      detail = Copy.Gap.fixedDetail(minutes)
    }
    if held { detail += Copy.middleDot + Copy.Gap.fromTomorrow }
  }

  /// The sheet's answer: a fixed gap as chosen, or growing from where it is now. A gap that starts
  /// growing begins at least at a new install's.
  public func choice(grows: Bool, fixed minutes: Int, config: TollConfig = .defaults)
    -> Gap.Setting
  {
    guard grows else { return .fixed(minutes) }
    if case .grows(let now) = setting { return .grows(now) }
    return Gap.clamped(
      .grows(max(minutes, config.limits(side).start)), target: target,
      limits: config.limits(side))
  }

  /// Settings › Sleep's row: "10:30 pm – 7:00 am · 15 min before · 10 min after", as chosen, a
  /// change held through tonight included (B-3). Weeknights' hours when weekends differ.
  public static func sleepRow(_ state: DuskState) -> String {
    var sleep = state.sleepBlock
    if let id = sleep?.id, case .save(let held) = state.pending[id] { sleep = held }
    let hours = sleep?.schedule.windows.first.map { Copy.span($0, short: true) } ?? ""
    return Copy.Fit.rowDetail(
      sleep: hours, before: state.gap.upcoming, after: state.after.upcoming)
  }

  /// The minutes the sheet's fixed gap opens on.
  public var minutes: Int {
    switch setting {
    case .grows(let minutes), .fixed(let minutes): minutes
    }
  }

  public var grows: Bool { if case .grows = setting { true } else { false } }
}

/// The words on Tonight's gap cards (D76): Monday's, the week's start (D135), and the one offer to an
/// install from before it.
public struct GapCard: Equatable, Sendable {
  public var title: String
  public var detail: String?
  /// "Keep 15", "Turn on"; nil when the card only informs (an ease, D65).
  public var action: String?
  public var dismiss: String

  init?(
    _ card: TonightCard, state: DuskState, now: Date, calendar: Calendar, config: TollConfig,
    insight: ModelReading.Insight? = nil
  ) {
    switch card {
    case .gapWeek:
      guard
        let (lock, changes) = WeekLock.mondayCard(
          state, now: now, calendar: calendar, insight: insight)
      else { return nil }
      (title, detail, dismiss) = (lock.title, lock.detail, Copy.Gap.okay)
      // A rise offers last week's back, fixed (D135); an ease only informs (D65).
      let grew = changes.filter(\.grew)
      switch grew.count {
      case 0: action = nil
      case 1: action = Copy.Gap.keep(grew[0].from)
      default: action = Copy.Gap.keepBoth
      }
    case .timingWeek:
      guard let lock = WeekLock.timingCard(state, now: now, calendar: calendar, insight: insight)
      else { return nil }
      (title, detail, action, dismiss) = (lock.title, lock.detail, nil, Copy.Gap.okay)
    case .gapOffer:
      guard
        let schedule = state.sleepBlock?.schedule.locking(config.gap.start),
        let start = schedule.nextStart(after: now, calendar: calendar),
        let night = schedule.occurrence(containing: start, calendar: calendar)
      else { return nil }
      title = Copy.Gap.offerCard(config.gap.start)
      detail = Copy.Gap.offerDetail(
        lock: Copy.time(start, in: calendar), wake: Copy.time(night.end, in: calendar))
      action = Copy.Gap.turnOn
      dismiss = Copy.Home.notNow
    case .home, .headsUp, .beforeBed, .dawn:
      return nil
    }
  }
}

extension HomeSnapshot {
  static func gapCard(
    _ card: TonightCard?, state: DuskState, now: Date, calendar: Calendar, config: TollConfig,
    insight: ModelReading.Insight? = nil
  ) -> GapCard? {
    card.flatMap {
      GapCard($0, state: state, now: now, calendar: calendar, config: config, insight: insight)
    }
  }
}
