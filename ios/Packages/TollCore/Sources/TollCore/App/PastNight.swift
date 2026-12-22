import Foundation

/// A night as the night log keeps it (D62): its key, whether the block ran, and what Your sleep
/// counts over long ranges. The transition log holds about ten nights, so anything counted over more
/// reads these.
public struct PastNight: Equatable, Sendable {
  public var night: Date
  public var ran: Bool
  public var start: Date?
  public var end: Date?
  /// Nil in records written before the record kept it; the block's first-on to last-off stands in.
  public var locked: TimeInterval?
  /// When each "Never mind" tap was; nil in records written before the record kept them.
  public var taps: [Date]?
  /// Health's sleep for the night, from the record's correction (#144); nil without one.
  public var slept: Slept?
  /// The last reach for a locked app while the night was on: the stand-in for falling asleep
  /// without Health (#87). Nil on a night with none.
  public var lastReach: Date?
  /// Every reach for a locked app while the night was on ("Never mind" and "Pause in Dusk"), and
  /// the pauses taken; nil in records written before the record kept them.
  public var reaches: Int?
  public var pauses: Int?
  /// Dusk was off: turned off from Settings (D141), or after the free nights. Not a night that
  /// didn't lock, so Your sleep's measures leave it out, as the week's dots do.
  public var off = false
  /// Brought back from the night ledger after a reinstall or on a new phone (D143), not recorded
  /// by this phone: it counts in Your sleep and the sky, but not as this phone's first night, and
  /// not as sleep the model learned from.
  public var restored = false
  /// Whether the lock came when it was due (#313).
  public var outcome = LockOutcome.unknown

  /// One night's sleep as Health measured it: when it began and ended, and the minutes asleep.
  public struct Slept: Equatable, Sendable {
    public var onset: Date
    public var wake: Date
    public var minutes: Int

    public init(onset: Date, wake: Date, minutes: Int) {
      self.onset = onset
      self.wake = wake
      self.minutes = minutes
    }
  }

  public init(
    night: Date, ran: Bool, start: Date? = nil, end: Date? = nil, locked: TimeInterval? = nil,
    taps: [Date]? = nil, slept: Slept? = nil, lastReach: Date? = nil, reaches: Int? = nil,
    pauses: Int? = nil, restored: Bool = false
  ) {
    self.restored = restored
    self.night = night
    self.ran = ran
    self.start = start
    self.end = end
    self.locked = locked
    self.taps = taps
    self.slept = slept
    self.lastReach = lastReach
    self.reaches = reaches
    self.pauses = pauses
  }

  init(_ facts: NightFacts) {
    self.init(
      night: facts.night, ran: facts.ran, start: facts.blockStart,
      end: facts.ran ? facts.blockEnd ?? facts.plannedEnd : nil, locked: facts.locked,
      taps: facts.taps, lastReach: facts.lastReach, reaches: facts.stops + facts.doorAsks,
      pauses: facts.unlocksUsed)
    off = facts.paused && !facts.ran
    outcome = facts.outcome
  }

  /// How long the block kept the night's apps locked.
  public var lockedTime: TimeInterval {
    guard ran else { return 0 }
    if let locked { return locked }
    guard let start, let end else { return 0 }
    return max(0, end.timeIntervalSince(start))
  }

  /// Every ended night, oldest first: the night log's records, and the transition log's nights not
  /// recorded yet (the app records on foreground). A record wins over the log, which may have trimmed
  /// the start of its oldest night; the log fills in taps an older record didn't keep.
  public static func merged(
    history: [PastNight], state: DuskState, log: [Transition], now: Date, calendar: Calendar,
    regret: TimeInterval = 120, record: TollConfig.Record = TollConfig.defaults.record
  ) -> [PastNight] {
    var byNight = Dictionary(
      history.map { ($0.night, $0) }, uniquingKeysWith: { first, _ in first })
    let lines = log.sorted { $0.at < $1.at }
    if let sleep = state.sleepBlock, let setup = state.setupFinishedAt {
      // Nights before the log's first line would all read as not run; they're in the history.
      let since = max(setup, lines.first.map { $0.at.addingTimeInterval(-86_400) } ?? setup)
      for facts in NightFacts.ended(
        log: lines, sleep: sleep, gap: state.gap, after: state.after, timing: state.timing,
        since: since, now: now, calendar: calendar, regret: regret, off: state.offs,
        location: state.location, record: record)
      {
        guard var recorded = byNight[facts.night], recorded.ran || !facts.ran else {
          byNight[facts.night] = PastNight(facts)
          continue
        }
        // A night recorded by a build that kept no outcome, still in the log.
        if recorded.outcome == .unknown, recorded.ran == facts.ran {
          recorded.outcome = facts.outcome
        }
        if recorded.taps == nil, recorded.ran == facts.ran { recorded.taps = facts.taps }
        byNight[facts.night] = recorded
      }
    }
    return byNight.values.sorted { $0.night < $1.night }
  }

  /// Settings' "Last night": the latest night the block ran, with its day (the audit: a bare
  /// "10:30 pm – 7:00 am" could be Study's).
  public static func latest(
    history: [PastNight], state: DuskState, log: [Transition], now: Date, calendar: Calendar
  ) -> PastNight? {
    merged(history: history, state: state, log: log, now: now, calendar: calendar)
      .last { $0.ran && $0.start != nil }
  }
}
