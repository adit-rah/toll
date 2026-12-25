import Foundation
import Promises
import Synchronization

/// A lock that keeps its word and touches nothing: every answer is worked out from what was asked and
/// the time. The daytime locks and places are kept and don't lock.
public final class StandInLock: LockPart {
  struct Tonight {
    var span: Span
    var why: Changed
    var before: (span: Span, why: Changed)?
    var undoUntil: Date?
  }
  struct Unlock {
    let kind: UnlockKind
    let opens: Date
    let closes: Date
    let counted: Bool
  }
  struct Kept {
    var hours: UsualHours
    var rules = NightRules()
    var daytime: [DaytimeLock] = []
    var places: [SavedPlace] = []
    var records: [NightRecord]
    /// New hours saved during a lock, and when they start.
    var next: (hours: UsualHours, from: Date)?
    var nights: [Night: Tonight] = [:]
    var ended: Set<Night> = []
    var pause: (why: PauseReason, from: Date, until: Date?)?
    var unlocks: [Unlock] = []
    var pretend: LockState?
    var isSetUp = true
  }
  private let kept: Mutex<Kept>
  let calendar: Calendar
  private let apps: Int

  public init(_ person: Person, apps: Int = 6, nights: [NightRecord] = []) {
    let lock = person.asleep.adding(-30).rounded(to: 10)
    let week = UsualHours.Hours(lock: lock, unlock: person.awake)
    let weekend = UsualHours.Hours(
      lock: lock.adding(person.weekendLater), unlock: person.awake.adding(person.weekendLater))
    kept = Mutex(Kept(hours: .init(weeknights: week, weekend: weekend), records: nights))
    calendar = person.calendar
    self.apps = apps
  }

  public func usual() -> UsualHours? { kept.withLock { $0.isSetUp ? $0.hours : nil } }
  public func rules() -> NightRules { kept.withLock { $0.rules } }
  public func daytime() -> [DaytimeLock] { kept.withLock { $0.daytime } }
  public func places() -> [SavedPlace] { kept.withLock { $0.places } }
  public func nights() -> [NightRecord] { kept.withLock { $0.records } }

  /// Shows a page in a state a real lock reaches on its own, such as `.broken`. Nil goes back.
  public func pretend(_ state: LockState?) { kept.withLock { $0.pretend = state } }

  public func status(at now: Date) -> LockStatus { kept.withLock { status($0, at: now) } }

  // MARK: What's true at a moment

  /// The lock that's on, or the next one, looking a week ahead. Two nights can overlap for someone who
  /// sleeps by day or has just changed their hours: the one that began first is on until it ends.
  func lock(_ kept: Kept, at now: Date) -> (night: Night, span: Span)? {
    let tonight = Night(containing: now, in: calendar)
    let ahead = (-1...8).compactMap { days -> (night: Night, span: Span)? in
      let night = tonight.adding(days, in: calendar)
      return whatIsLeft(of: night, kept, at: now).map { (night, $0) }
    }
    return ahead.filter { $0.span.contains(now) }.min { $0.span.lock < $1.span.lock }
      ?? ahead.min { $0.span.lock < $1.span.lock }
  }

  /// A night's lock with a pause taken out of it. Nil when nothing of it is left.
  private func whatIsLeft(of night: Night, _ kept: Kept, at now: Date) -> Span? {
    guard !kept.ended.contains(night), let span = span(kept, night), span.unlock > now else {
      return nil
    }
    guard let pause = kept.pause, span.unlock > pause.from,
      pause.until.map({ span.lock < $0 }) ?? true, kept.nights[night]?.why != .byHand
    else { return span }
    // A pause that ends inside the night locks from there on.
    guard let until = pause.until, until < span.unlock else { return nil }
    return Span(lock: until, unlock: span.unlock)
  }

  private func span(_ kept: Kept, _ night: Night) -> Span? {
    if let changed = kept.nights[night] { return changed.why == .skipped ? nil : changed.span }
    return usualSpan(kept, night)
  }

  func usualSpan(_ kept: Kept, _ night: Night) -> Span? {
    func span(_ hours: UsualHours) -> Span? {
      hours.byWeekday[night.weekday(in: calendar)].flatMap {
        night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
      }
    }
    if let next = kept.next, let new = span(next.hours), new.lock >= next.from { return new }
    return span(kept.hours)
  }

  /// Unlocks left in the week that starts on Monday at noon.
  private func left(_ kept: Kept, at now: Date) -> Int? {
    kept.rules.unlocksAWeek.map { allowed in
      var monday = Night(containing: now, in: calendar)
      while monday.weekday(in: calendar) != 2 { monday = monday.adding(-1, in: calendar) }
      let used = kept.unlocks.count {
        $0.counted && $0.opens <= now && Night(containing: $0.opens, in: calendar) >= monday
      }
      return max(0, allowed - used)
    }
  }

  func status(_ kept: Kept, at now: Date) -> LockStatus {
    let next = lock(kept, at: now)
    let changed = next.flatMap { kept.nights[$0.night]?.why }
    var waiting: Waiting?
    if let pause = kept.pause, pause.from > now { waiting = .pause(pause.why, until: pause.until) }
    if let hours = kept.next, hours.from > now { waiting = .newTimes }
    return LockStatus(
      kept.pretend ?? state(kept, next, at: now), span: next?.span, apps: apps,
      unlocksLeft: left(kept, at: now), version: 0, tonight: changed, waiting: waiting)
  }

  private func state(_ kept: Kept, _ next: (night: Night, span: Span)?, at now: Date) -> LockState {
    guard kept.isSetUp else { return .notSetUp(.times) }
    if let next, next.span.contains(now) {
      if let unlock = kept.unlocks.last, now < unlock.closes, unlock.opens < next.span.unlock {
        return now < unlock.opens
          ? .waiting(opens: unlock.opens)
          : .unlocked(unlock.kind, locksAgain: min(unlock.closes, next.span.unlock))
      }
      let tonight = kept.nights[next.night]
      return .locked(
        .init(
          since: next.span.lock, early: tonight?.why == .byHand,
          undoUntil: tonight?.undoUntil.flatMap { $0 > now ? $0 : nil },
          morning: next.span.unlock.timeIntervalSince(now) <= 3600))
    }
    if let pause = kept.pause, pause.from <= now, pause.until.map({ now < $0 }) ?? true {
      return .paused(pause.why, until: pause.until)
    }
    let skipped = kept.nights.contains { night, tonight in
      tonight.why == .skipped && now < tonight.span.unlock
        && night <= Night(containing: now, in: calendar)
    }
    return skipped ? .skipped : .open
  }

  // MARK: What a command does

  public func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    kept.withLock { kept in
      if let next = kept.next, next.from <= now {
        kept.hours = next.hours
        kept.next = nil
      }
      let refusal = carryOut(command, &kept, at: now)
      let after = status(kept, at: now)
      if let refusal { return .refused(refusal, after) }
      return after.waiting == nil ? .done(after) : .fromMorning(after)
    }
  }

  private func carryOut(_ command: LockCommand, _ kept: inout Kept, at now: Date)
    -> LockAnswer.Refusal?
  {
    let next = lock(kept, at: now)
    let isOn = next?.span.contains(now) == true
    switch command {
    case .lockNow, .lockLater, .turnIn, .tonight, .skipTonight, .undo, .useUsualTonight:
      return change(command, &kept, next, at: now)
    case .unlock(let kind):
      guard isOn else { return .notLocked }
      if let open = kept.unlocks.last, open.opens <= now, now < open.closes { return nil }
      if kind == .fiveMinutes {
        guard left(kept, at: now) != 0 else { return .noUnlocksLeft }
        let opens = now.addingTimeInterval(60)
        kept.unlocks.append(
          .init(kind: kind, opens: opens, closes: opens.addingTimeInterval(300), counted: true))
      } else {
        dropWaiting(&kept, at: now)
        kept.unlocks.append(
          .init(kind: kind, opens: now, closes: now.addingTimeInterval(300), counted: false))
      }
    case .keepLocked: dropWaiting(&kept, at: now)
    case .lockAgain:
      guard let open = kept.unlocks.last, now < open.closes else { return .alreadyLocked }
      kept.unlocks[kept.unlocks.count - 1] = .init(
        kind: open.kind, opens: open.opens, closes: now,
        counted: open.counted && now.timeIntervalSince(open.opens) > 120)
    case .imUp:
      guard isOn, let next, next.span.unlock.timeIntervalSince(now) <= 3600 else {
        return isOn ? .tooEarly : .notLocked
      }
      kept.ended.insert(next.night)
    case .pause(let why, let until):
      kept.pause = (why, isOn ? next?.span.unlock ?? now : now, until)
    case .resume: kept.pause = nil
    case .setUsual(let hours):
      if isOn, let next { kept.next = (hours, next.span.unlock) } else { kept.hours = hours }
      kept.isSetUp = true
    case .setRules(let rules): kept.rules = rules
    case .saveDaytime(let lock):
      kept.daytime.removeAll { $0.id == lock.id }
      kept.daytime.append(lock)
    case .deleteDaytime(let id): kept.daytime.removeAll { $0.id == id }
    case .skipDaytimeToday: break
    case .savePlace(let place):
      kept.places.removeAll { $0.id == place.id }
      kept.places.append(place)
    case .deletePlace(let id): kept.places.removeAll { $0.id == id }
    case .deleteEverything:
      kept = Kept(hours: kept.hours, records: [])
      kept.isSetUp = false
    }
    return nil
  }

  private func dropWaiting(_ kept: inout Kept, at now: Date) {
    if let last = kept.unlocks.last, now < last.opens { kept.unlocks.removeLast() }
  }
}
