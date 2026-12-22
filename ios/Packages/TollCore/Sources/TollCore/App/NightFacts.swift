import Foundation

/// One Sleep night as Dusk saw it, from the transition log (#51): when the block ran, how often the
/// block screen was tapped and when last, the pauses (D67; named unlocks here and in the record), and
/// nights that couldn't block (away, paused, Screen Time off). The night record (`NightRecordLine`) carries these, beside Health's sleep
/// (#86), for the improvement measures (#87) and the sleep model (#59).
public struct NightFacts: Equatable, Sendable {
  /// The night's key: the day it starts, noon to noon (as This week keys it). A lock that holds
  /// noon keeps its afternoon (`NightKeys`, D140).
  public var night: Date
  /// When the lock was planned to start: the gap before sleep (D76).
  public var plannedStart: Date
  /// When the lock was planned to end: the buffer after waking (#144).
  public var plannedEnd: Date
  /// Bed, when the person planned to fall asleep; the record's `planned_bedtime` (D76, #144).
  public var bed: Date
  /// Wake, the end of planned sleep; the record's `planned_wake` (#144).
  public var wake: Date
  /// Minutes the lock started before bed that night.
  public var gap: Int
  /// Minutes the lock stayed on after wake that night (#144).
  public var after: Int = 0
  /// Personal timing's start for the night's week (D99), when one was in force; the lock started
  /// its offset from the plan, bed minus `gap`.
  public var hold: Timing.Hold?
  public var blockStart: Date?
  public var blockEnd: Date?
  /// The latest arrival home before the night ended.
  public var homeArrival: Date?
  public var away: Bool
  public var paused: Bool
  public var screenTimeOff: Bool
  /// "Never mind" taps while Sleep was on (D46).
  public var stops: Int
  /// "Use a pause" taps while Sleep was on.
  public var doorAsks: Int
  /// The last time the block screen was tapped while Sleep was on: when the phone was last reached
  /// for, the stand-in for sleep onset when Health has none (#87).
  public var lastReach: Date?
  public var unlocksUsed: Int
  public var unlocksReturned: Int
  public var weekend: Bool
  /// The last helper opened before bed that night (D80): private, for the pilot, never shown.
  public var helper: Helper?
  /// How long the night's block shielded, pauses left out: Your sleep's hours (the audit), which the
  /// record keeps once the transition log has trimmed the night.
  public var locked: TimeInterval = 0
  /// When each "Never mind" tap was, for Your sleep's hours of the night.
  public var taps: [Date] = []
  /// Pauses opened that night by where they were asked, as Monday's rule counts them (D97): in the
  /// buffer before sleep or in the one after waking; one asked while asleep counts against neither.
  /// The buffer suggestion reads them back (#145).
  public var pausesBefore = 0
  public var pausesAfter = 0
  /// Pause waits started and cancelled (D-3), for tuning the pause's numbers (#61).
  public var waits = 0
  public var waitsCancelled = 0

  /// Whether the lock came when it was due (#313).
  public var outcome = LockOutcome.unknown

  public var ran: Bool { blockStart != nil }

  /// Every Sleep night from setup that has ended by `now`, oldest first. `sleep` is the block as
  /// stored, bed to wake; each night's lock starts the gap it had then before bed (D76), moved by
  /// the week's start personal timing held then (D99), and ends the buffer it had then after wake
  /// (#144). A lock that holds noon (sleep in the day) is one night, not two (D140). A night whose
  /// bed came while Dusk was turned off is Off, `paused`, as after the free nights (D141).
  public static func ended(
    log: [Transition], sleep: Block, gap: Gap = Gap(), after: Gap = Gap(),
    timing: Timing = Timing(), since setup: Date?, now: Date, calendar: Calendar,
    regret: TimeInterval = 120, sweep: TimeInterval = TollConfig.defaults.sweep.reach,
    off: [DuskOff] = [], location: LocationMode = .places,
    record: TollConfig.Record = TollConfig.defaults.record
  ) -> [NightFacts] {
    func isSleep(_ line: Transition) -> Bool {
      if line.screenTime == false { return false }
      guard let active = line.active else { return line.blockOn }
      return active.contains(sleep.id)
    }
    guard let setup else { return [] }
    let lines = log.sorted { $0.at < $1.at }
    let plans = NightPlan.all(
      sleep: sleep, gap: gap, after: after, timing: timing, since: setup, now: now,
      calendar: calendar)
    let keys = NightKeys.from(
      log: lines, sleep: sleep, gap: gap, after: after, timing: timing, since: setup, now: now,
      calendar: calendar, sweep: sweep)
    let byNight = Dictionary(grouping: lines, by: { keys.key($0.at) })
    let rule = LockRule(
      lines: lines, sleep: sleep, location: location, off: off, setup: setup, record: record)
    var nights: [NightFacts] = []
    for (index, plan) in plans.enumerated() {
      // A lock held past its planned end after a change of time zone ends where its lines do,
      // and its night isn't over while it's on (D148).
      let lock = keys.lock(of: plan.day)
      let (day, end) = (plan.day, max(plan.end, lock.end ?? plan.end))
      let occurrence = TimeWindow.Night(start: plan.bed, end: plan.wake)
      guard !lock.open, end <= now, plan.end > setup else { continue }
      let group = byNight[day] ?? []
      var facts = NightFacts(
        night: day, plannedStart: plan.plannedStart, plannedEnd: end, bed: plan.bed,
        wake: plan.wake, gap: plan.gap, after: plan.after, away: false, paused: false,
        screenTimeOff: false, stops: 0, doorAsks: 0, unlocksUsed: 0, unlocksReturned: 0,
        weekend: [6, 7].contains(calendar.component(.weekday, from: plan.bed)))
      facts.hold = plan.hold
      facts.paused = off.covers(plan.bed)
      var lastSleeping: Date?
      var lockedSince: Date?
      var wasOpen = false
      var opened: Date?
      var asked: Date?
      // A day block's pause, even one asked for during the night, is that block's (D136).
      var nightAsk = false
      for line in group {
        let sleeping = isSleep(line)
        if sleeping {
          if facts.blockStart == nil { facts.blockStart = line.at }
          lastSleeping = line.at
          if line.cause == .blockScreen || line.cause == .doorAsked {
            if line.cause == .blockScreen {
              facts.stops += 1
              facts.taps.append(line.at)
            } else {
              facts.doorAsks += 1
            }
            facts.lastReach = line.at
          }
        } else if let last = lastSleeping, facts.blockEnd.map({ $0 < last }) ?? true {
          facts.blockEnd = line.at
        }
        // Before bed only: one opened lying awake (D138) isn't what the record's field means.
        if let helper = line.cause.helper, line.at < occurrence.start { facts.helper = helper }
        if line.cause == .arrived, line.home == true, line.at < end {
          facts.homeArrival = line.at
        }
        if !line.entitled { facts.paused = true }
        if line.screenTime == false { facts.screenTimeOff = true }
        if !sleeping, line.inWindow, line.home == false { facts.away = true }
        let isOpen = line.pauses(sleep.id)
        let locking = sleeping && !isOpen
        if locking, lockedSince == nil { lockedSince = line.at }
        if !locking, let since = lockedSince {
          facts.locked += line.at.timeIntervalSince(since)
          lockedSince = nil
        }
        if sleeping, line.cause == .doorChosen {
          nightAsk = line.doorIs(sleep.id)
          if nightAsk {
            facts.waits += 1
            asked = line.at
          }
        }
        if sleeping, nightAsk, line.cause == .doorCancelled { facts.waitsCancelled += 1 }
        if isOpen, !wasOpen, sleeping {
          facts.unlocksUsed += 1
          opened = line.at
          let at = asked ?? line.at
          if at < occurrence.start {
            facts.pausesBefore += 1
          } else if at >= occurrence.end {
            facts.pausesAfter += 1
          }
          asked = nil
        }
        if line.cause == .doorLocked, let at = opened, line.at.timeIntervalSince(at) <= regret {
          facts.unlocksUsed -= 1
          facts.unlocksReturned += 1
          opened = nil
        }
        wasOpen = isOpen
      }
      // A missed end-of-night wake still stops counting at the night's end.
      if let since = lockedSince { facts.locked += max(0, end.timeIntervalSince(since)) }
      if facts.ran { facts.away = false }
      facts.outcome = rule.outcome(
        plannedStart: plan.plannedStart, end: end, blockStart: facts.blockStart,
        next: plans.indices.contains(index + 1) ? plans[index + 1].plannedStart : nil)
      nights.append(facts)
    }
    return nights
  }

  /// Last night's lines, for its card's bar: those `ended` counted for it (D140).
  static func lines(
    of night: Date, in log: [Transition], sleep: Block, gap: Gap, after: Gap, timing: Timing,
    since setup: Date, now: Date, calendar: Calendar, sweep: TimeInterval
  ) -> [Transition] {
    let keys = NightKeys.from(
      log: log, sleep: sleep, gap: gap, after: after, timing: timing, since: setup, now: now,
      calendar: calendar, sweep: sweep)
    return log.filter { keys.key($0.at) == night }
  }
}
