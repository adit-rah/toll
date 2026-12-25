import Foundation
import Promises

/// When apps lock, before anyone has agreed to it: from the plan, or from times just typed.
struct LockTimes: Sendable, Equatable {
  struct Pair: Sendable, Equatable {
    var lock: TimeOfDay
    var unlock: TimeOfDay
  }
  var week: Pair
  /// Friday and Saturday nights, when they differ.
  var weekend: Pair?

  init?(_ plan: Plan?) {
    guard let plan, let week = Self.pair(plan.lines) else { return nil }
    self.week = week
    weekend = plan.weekend.flatMap(Self.pair).flatMap { $0 == week ? nil : $0 }
  }

  private static func pair(_ lines: [PlanLine]) -> Pair? {
    guard let lock = lines.first(where: { $0.kind == .lock })?.time,
      let unlock = lines.first(where: { $0.kind == .unlock })?.time
    else { return nil }
    return Pair(lock: lock, unlock: unlock)
  }

  func span(of night: Night, in calendar: Calendar) -> Span? {
    let pair = night.isWeekend(in: calendar) ? weekend ?? week : week
    return night.span(lock: pair.lock, unlock: pair.unlock, in: calendar)
  }

  private func spans(around now: Snapshot) -> [Span] {
    (-1...2).compactMap { span(of: now.night.adding($0, in: now.calendar), in: now.calendar) }
  }

  /// The lock that would be on now, had it been agreed to earlier.
  func on(_ now: Snapshot) -> Span? { spans(around: now).first { $0.contains(now.now) } }

  /// The first one still to come.
  func next(_ now: Snapshot) -> Span? { spans(around: now).first { $0.lock > now.now } }
}

extension Setup {
  /// What the plan will make of times that were typed. Nil when it has to be asked.
  static func lock(for times: SleepTimes, _ state: State) -> TimeOfDay {
    let from = state.thinks ? state.kept.bed ?? times.asleep : times.asleep
    return from.adding(-Numbers.lockBefore)
  }

  static func draft(_ state: State, _ now: Snapshot) -> Draft {
    if let draft = state.draft { return draft }
    if let week = state.kept.week { return Draft(week: week, weekend: state.kept.weekend) }
    if state.leavesSleepAlone, let known = LockTimes(now.plan) {
      func times(_ pair: LockTimes.Pair) -> SleepTimes {
        SleepTimes(asleep: pair.lock.adding(Numbers.lockBefore), awake: pair.unlock)
      }
      return Draft(week: times(known.week), weekend: known.weekend.map(times))
    }
    return found(now) ?? Draft(week: SleepTimes(asleep: Numbers.asleep, awake: Numbers.awake))
  }

  /// What their nights or steps say. The plan leaves it out for someone who shouldn't see it.
  static func found(_ now: Snapshot) -> Draft? {
    func times(_ asleep: FactKey<TimeOfDay>, _ awake: FactKey<TimeOfDay>) -> SleepTimes? {
      guard let asleep = now.facts.value(asleep, at: now.now),
        let awake = now.facts.value(awake, at: now.now)
      else { return nil }
      return SleepTimes(asleep: asleep, awake: awake)
    }
    guard let week = times(.asleep, .awake) else { return nil }
    let weekend = times(.asleepWeekend, .awakeWeekend)
    return Draft(week: week, weekend: weekend == week ? nil : weekend)
  }

  /// A weekend to start from: later, as most are.
  static func weekend(after week: SleepTimes) -> SleepTimes {
    let later = SleepTimes(
      asleep: week.asleep.adding(Numbers.weekendAsleepLater),
      awake: week.awake.adding(Numbers.weekendAwakeLater))
    return later.isPossible ? later : week
  }

  /// A step that the lock couldn't hold leaves the times as they are.
  static func move(_ id: String, by minutes: Int, _ state: inout State, _ now: Snapshot) {
    var draft = draft(state, now)
    var times = id.hasPrefix("weekend") ? draft.weekend ?? weekend(after: draft.week) : draft.week
    if id.hasSuffix("awake") {
      times.awake = times.awake.adding(minutes)
    } else {
      times.asleep = times.asleep.adding(minutes)
    }
    guard times.isPossible else { return }
    if id.hasPrefix("weekend") { draft.weekend = times } else { draft.week = times }
    state.draft = draft
  }

  static func bed(_ state: State, _ now: Snapshot) -> TimeOfDay {
    state.bed ?? state.kept.bed
      ?? draft(state, now).week.asleep.adding(-Numbers.lyingAwake)
  }

  static func moveBed(by minutes: Int, _ state: inout State, _ now: Snapshot) {
    let bed = bed(state, now).adding(minutes)
    let awake = draft(state, now).week.awake
    if SleepTimes(asleep: bed, awake: awake).isPossible { state.bed = bed }
  }
}
