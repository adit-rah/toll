import Foundation
import Promises

/// When apps lock, before anyone has agreed to it: from the plan, or from times just typed.
struct LockTimes: Sendable, Equatable {
  typealias Pair = UsualHours.Hours
  var week: Pair
  /// Friday and Saturday nights, when they differ.
  var weekend: Pair?
  /// Every evening's own, once the lock has them.
  private var each: UsualHours?

  init(week: Pair, weekend: Pair? = nil) {
    self.week = week
    self.weekend = weekend.flatMap { $0.isSame(as: week) ? nil : $0 }
  }

  init?(_ plan: Plan?) {
    guard let plan, let week = Self.pair(plan.lines) else { return nil }
    self.week = week
    weekend = plan.weekend.flatMap(Self.pair).flatMap { $0.isSame(as: week) ? nil : $0 }
  }

  init?(hours: UsualHours) {
    guard let week = (1...5).compactMap({ hours.byWeekday[$0] }).first else { return nil }
    self.init(week: week, weekend: hours.byWeekday[6] ?? hours.byWeekday[7])
    each = hours
  }

  var hours: UsualHours { each ?? UsualHours(weeknights: week, weekend: weekend ?? week) }

  /// What the lock has, or before it has anything, what the plan would give it.
  init?(_ now: Snapshot) {
    guard let own = now.usual.flatMap(Self.init(hours:)) else {
      self.init(now.plan)
      return
    }
    self = own
  }

  /// The hours of all seven, when they're more than a week and a weekend.
  var byDay: UsualHours? {
    guard let each else { return nil }
    let two = UsualHours(weeknights: week, weekend: weekend ?? week)
    return (1...7).allSatisfy { each.byWeekday[$0]?.isSame(as: two.byWeekday[$0]) == true }
      ? nil : each
  }

  private static func pair(_ lines: [PlanLine]) -> Pair? {
    guard let lock = lines.first(where: { $0.kind == .lock })?.time,
      let unlock = lines.first(where: { $0.kind == .unlock })?.time
    else { return nil }
    return Pair(lock: lock, unlock: unlock)
  }

  func span(of night: Night, in calendar: Calendar) -> Span? {
    let two = night.isWeekend(in: calendar) ? weekend ?? week : week
    guard let pair = each.map({ $0.byWeekday[night.weekday(in: calendar)] }) ?? two else {
      return nil
    }
    return night.span(lock: pair.lock, unlock: pair.unlock, in: calendar)
  }

  private func spans(around now: Snapshot) -> [Span] {
    (-1...2).compactMap { span(of: now.night.adding($0, in: now.calendar), in: now.calendar) }
  }

  /// The lock that would be on now, had it been agreed to earlier. Started at the very moment one
  /// begins, the lock takes it, so that one is still to come.
  func on(_ now: Snapshot) -> Span? {
    spans(around: now).first { $0.lock < now.now && $0.contains(now.now) }
  }

  /// The first one still to come.
  func next(_ now: Snapshot) -> Span? { spans(around: now).first { $0.lock >= now.now } }
}

extension UsualHours.Hours {
  func isSame(as other: Self?) -> Bool { lock == other?.lock && unlock == other?.unlock }
}

extension Setup {
  /// What the plan will make of times that were typed: a weekend follows the weeknights, and no more
  /// than an hour later.
  static func locks(for times: Draft, bed: TimeOfDay?, _ now: Snapshot) -> LockTimes {
    let week = LockTimes.Pair(
      lock: bed?.adding(-Numbers.lockBefore) ?? times.week.asleep.adding(-before(now)),
      unlock: times.week.awake)
    guard let weekend = times.weekend else { return LockTimes(week: week) }
    func later(_ from: TimeOfDay, _ to: TimeOfDay, _ most: Int) -> Int {
      min(max(0, from.minutes(to: to)), most)
    }
    let wake = later(times.week.awake, weekend.awake, Numbers.weekendLaterMost)
    let lock = later(times.week.asleep, weekend.asleep, wake)
    return LockTimes(
      week: week,
      weekend: .init(lock: week.lock.adding(lock), unlock: week.unlock.adding(wake)))
  }

  /// Someone who chose an easier start has the lock closer to sleep, and keeps that with new times.
  private static func before(_ now: Snapshot) -> Int {
    guard let asleep = found(now)?.week.asleep, let lock = LockTimes(now.plan)?.week.lock,
      lock == asleep.adding(-Numbers.easyLockBefore)
    else { return Numbers.lockBefore }
    return Numbers.easyLockBefore
  }

  /// The bed time the lock is counted back from, for whoever said they can't stop thinking.
  static func countsFromBed(_ state: State) -> TimeOfDay? { state.thinks ? state.kept.bed : nil }

  static func draft(_ state: State, _ now: Snapshot) -> Draft {
    if let draft = state.draft { return draft }
    if let week = state.kept.week { return Draft(week: week, weekend: state.kept.weekend) }
    return (state.isAgain ? filledIn(now) : found(now))
      ?? Draft(week: SleepTimes(asleep: Numbers.asleep, awake: Numbers.awake))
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

  /// A step past what the lock can hold leaves the times as they are.
  static func move(_ id: String, by minutes: Int, _ state: inout State, _ now: Snapshot) {
    var draft = draft(state, now)
    let shown = id.hasPrefix("weekend") ? draft.weekend ?? weekend(after: draft.week) : draft.week
    // A fast step past the limit goes as far as it can.
    let side: WritableKeyPath<SleepTimes, TimeOfDay> = id.hasSuffix("awake") ? \.awake : \.asleep
    let steps = stride(from: minutes, to: 0, by: minutes > 0 ? -Numbers.step : Numbers.step)
    guard let times = steps.lazy.compactMap({ shown.moving(side, by: $0) }).first else { return }
    if id.hasPrefix("weekend") { draft.weekend = times } else { draft.week = times }
    state.draft = draft
  }

  static func bed(_ state: State, _ now: Snapshot) -> TimeOfDay {
    state.bed ?? state.kept.bed
      ?? draft(state, now).week.asleep.adding(-Numbers.lyingAwake)
  }

  static func inBed(_ state: State, _ now: Snapshot) -> SleepTimes {
    SleepTimes(asleep: bed(state, now), awake: draft(state, now).week.awake)
  }

  static func moveBed(by minutes: Int, _ state: inout State, _ now: Snapshot) {
    if let next = inBed(state, now).moving(\.asleep, by: minutes) { state.bed = next.asleep }
  }
}
