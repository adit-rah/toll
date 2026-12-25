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
    /// Locked by hand in hours that had been let go. Undo lets them go again.
    var wasLetGo = false
  }
  struct Unlock {
    let kind: UnlockKind
    let opens: Date
    let closes: Date
    let counted: Bool
    var hasNoTimer = false
  }
  struct Kept {
    var hours: UsualHours
    var rules = NightRules()
    var daytime: [DaytimeLock] = []
    var places: [SavedPlace] = []
    var records: [NightRecord]
    /// New hours saved during a lock, and when they start.
    var next: (hours: UsualHours, from: Date)?
    /// Nights that keep the times they began with, whatever is saved after.
    var begun: [Night: Span] = [:]
    /// When a night that a pause had hidden came back.
    var lifted: [Night: Date] = [:]
    var nights: [Night: Tonight] = [:]
    /// Over, or let go: its hours had begun when they were set up or changed.
    var ended: Set<Night> = []
    /// Chosen before there were any times, a pause is part of setting up.
    var pause: (why: PauseReason, from: Date, until: Date?, isSettingUp: Bool)?
    var unlocks: [Unlock] = []
    var pretend: LockState?
    var isSetUp = true
    var apps: Int
    /// Apps chosen during a lock, and when they start.
    var nextApps: (count: Int, from: Date)?
    /// An early lock being ended: whose night, and when the wait is over.
    var ending: (night: Night, at: Date)?
    var refusesTimers = false
  }
  private let kept: Mutex<Kept>
  let calendar: Calendar

  public init(_ person: Person, apps: Int = 6, nights: [NightRecord] = []) {
    let lock = person.asleep.adding(-30).rounded(to: 10)
    let week = UsualHours.Hours(lock: lock, unlock: person.awake)
    let weekend = UsualHours.Hours(
      lock: lock.adding(person.weekendLater), unlock: person.awake.adding(person.weekendLater))
    let hours = UsualHours(weeknights: week, weekend: weekend)
    kept = Mutex(Kept(hours: hours, records: nights, apps: apps))
    calendar = person.calendar
  }

  public func usual() -> UsualHours? { kept.withLock { $0.isSetUp ? $0.hours : nil } }
  public func rules() -> NightRules { kept.withLock { $0.rules } }
  public func daytime() -> [DaytimeLock] { kept.withLock { $0.daytime } }
  public func places() -> [SavedPlace] { kept.withLock { $0.places } }
  public func nights() -> [NightRecord] { kept.withLock { $0.records } }

  /// Shows a page in a state a real lock reaches on its own, such as `.broken`. Nil goes back.
  public func pretend(_ state: LockState?) { kept.withLock { $0.pretend = state } }

  /// iPhone takes no new timer: nothing unlocks but "It's urgent", which then can't lock again.
  public func refuseTimers(_ refuses: Bool) { kept.withLock { $0.refusesTimers = refuses } }

  public func status(at now: Date) -> LockStatus {
    kept.withLock {
      settle(&$0, at: now)
      return status($0, at: now)
    }
  }

  /// What was waiting for a time that has come.
  private func settle(_ kept: inout Kept, at now: Date) {
    if let next = kept.next, next.from <= now {
      kept.hours = next.hours
      kept.next = nil
    }
    if let next = kept.nextApps, next.from <= now {
      kept.apps = next.count
      kept.nextApps = nil
    }
    if let ending = kept.ending, ending.at <= now {
      let before = kept.nights[ending.night]?.before
      kept.nights[ending.night] = before.map { Tonight(span: $0.span, why: $0.why) }
      kept.ending = nil
    }
  }

  // MARK: What's true at a moment

  /// The lock that's on, or the next one, looking a week ahead. Two nights can overlap for someone who
  /// sleeps by day or has just changed their hours: the one that came on first stays on until it ends,
  /// and of two that come on together, the one that ends later.
  func lock(_ kept: Kept, at now: Date) -> (night: Night, span: Span)? {
    let tonight = Night(containing: now, in: calendar)
    let ahead = (-1...8).compactMap { days -> (night: Night, span: Span)? in
      let night = tonight.adding(days, in: calendar)
      return whatIsLeft(of: night, kept, at: now).map { (night, $0) }
    }
    func first(_ a: (night: Night, span: Span), _ b: (night: Night, span: Span)) -> Bool {
      (a.span.lock, b.span.unlock) < (b.span.lock, a.span.unlock)
    }
    return ahead.filter { $0.span.contains(now) }.min(by: first) ?? ahead.min(by: first)
  }

  /// A night's lock with a pause taken out of it. Nil when nothing of it is left.
  private func whatIsLeft(of night: Night, _ kept: Kept, at now: Date) -> Span? {
    guard !kept.ended.contains(night), let whole = span(kept, night), whole.unlock > now else {
      return nil
    }
    let back = kept.lifted[night].map { max($0, whole.lock) } ?? whole.lock
    let span = Span(lock: back, unlock: whole.unlock)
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
    if let begun = kept.begun[night] { return begun }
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
      kept.pretend ?? state(kept, next, at: now), span: next?.span, apps: kept.apps,
      unlocksLeft: left(kept, at: now), version: 0, tonight: changed, waiting: waiting,
      hasNoTimerToLock: kept.unlocks.last.map {
        $0.hasNoTimer && $0.opens <= now && now < $0.closes
      } ?? false)
  }

  private func state(_ kept: Kept, _ next: (night: Night, span: Span)?, at now: Date) -> LockState {
    guard kept.isSetUp else { return .notSetUp(.times) }
    if let next, next.span.contains(now) {
      if let ending = kept.ending, ending.night == next.night {
        return .waiting(opens: ending.at)
      }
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
    let skipped = kept.nights.values.contains { tonight in
      tonight.why == .skipped && now < tonight.span.unlock
        && tonight.span.lock.timeIntervalSince(now) <= 86_400
    }
    return skipped ? .skipped : .open
  }

  // MARK: What a command does

  public func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    kept.withLock { kept in
      settle(&kept, at: now)
      let refusal = carryOut(command, &kept, at: now)
      let after = status(kept, at: now)
      if let refusal { return .refused(refusal, after) }
      var waits = after.waiting != nil
      if case .choose = command { waits = waits || kept.nextApps != nil }
      return waits ? .fromMorning(after) : .done(after)
    }
  }

  private func carryOut(_ command: LockCommand, _ kept: inout Kept, at now: Date)
    -> LockAnswer.Refusal?
  {
    let next = lock(kept, at: now)
    let isOn = kept.isSetUp && next?.span.contains(now) == true
    switch command {
    case .lockNow, .lockLater, .turnIn, .tonight, .skipTonight, .undo, .useUsualTonight:
      return change(command, &kept, next, at: now)
    case .endEarlyLock: return endEarly(&kept, next, at: now)
    case .choose(let apps, let id):
      // Daytime locks don't lock here, so only the night's apps show.
      guard id == nil else { break }
      if isOn, let next {
        kept.nextApps = (apps.count, next.span.unlock)
      } else {
        kept.apps = apps.count
      }
    case .refresh(let apps, let id):
      if id == nil { kept.apps = apps.count }
    case .unlock(let kind):
      guard isOn else { return .notLocked }
      if let open = kept.unlocks.last, open.opens <= now, now < open.closes { return nil }
      if kind == .fiveMinutes {
        guard !kept.refusesTimers else { return .timerRefused }
        guard left(kept, at: now) != 0 else { return .noUnlocksLeft }
        let opens = now.addingTimeInterval(60)
        kept.unlocks.append(
          .init(kind: kind, opens: opens, closes: opens.addingTimeInterval(300), counted: true))
      } else {
        dropWaiting(&kept, at: now)
        kept.unlocks.append(
          .init(
            kind: kind, opens: now, closes: now.addingTimeInterval(300), counted: false,
            hasNoTimer: kept.refusesTimers))
      }
    case .keepLocked:
      kept.ending = nil
      dropWaiting(&kept, at: now)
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
      let isSettingUp = !kept.isSetUp || kept.pause?.isSettingUp == true
      lift(&kept, at: now)
      kept.pause = (why, isOn ? next?.span.unlock ?? now : now, until, isSettingUp)
    case .resume:
      if kept.pause?.isSettingUp == true {
        kept.pause = nil
        letGo(&kept, at: now)
      } else {
        lift(&kept, at: now)
      }
    case .setUsual(let hours):
      guard hours.byWeekday.values.allSatisfy({ isLongEnough($0.lock, $0.unlock) }) else {
        return .tooShort
      }
      if isOn, let next {
        keepBegun(&kept, at: now)
        kept.next = (hours, next.span.unlock)
      } else {
        kept.hours = hours
      }
      kept.isSetUp = true
      if !isOn { letGo(&kept, at: now) }
    case .setRules(let rules): kept.rules = rules
    case .saveDaytime(let lock):
      guard isLongEnough(lock.from, lock.to) else { return .tooShort }
      kept.daytime.removeAll { $0.id == lock.id }
      kept.daytime.append(lock)
    case .deleteDaytime(let id): kept.daytime.removeAll { $0.id == id }
    case .skipDaytimeToday: break
    case .savePlace(let place):
      kept.places.removeAll { $0.id == place.id }
      kept.places.append(place)
    case .deletePlace(let id): kept.places.removeAll { $0.id == id }
    case .deleteEverything:
      kept = Kept(hours: kept.hours, records: [], apps: 0)
      kept.isSetUp = false
    }
    return nil
  }

  private func isLongEnough(_ from: TimeOfDay, _ to: TimeOfDay) -> Bool {
    from.minutes(to: to) == 0 || (from.minutes(to: to) + 1440) % 1440 >= 15
  }

  private func endEarly(
    _ kept: inout Kept, _ next: (night: Night, span: Span)?, at now: Date
  ) -> LockAnswer.Refusal? {
    guard let next, next.span.contains(now), let tonight = kept.nights[next.night],
      tonight.why == .byHand
    else { return .notLocked }
    let usual = tonight.before?.span ?? usualSpan(kept, next.night)
    let opens = now.addingTimeInterval(60)
    guard let usual, usual.lock > opens else { return .tooLate }
    guard !kept.refusesTimers else { return .timerRefused }
    kept.ending = (next.night, opens)
    return nil
  }

  /// Ends the pause, and notes when each night it had hidden came back, so that night doesn't count
  /// as having been on all along and take over from what is on now.
  private func lift(_ kept: inout Kept, at now: Date) {
    guard let pause = kept.pause else { return }
    kept.pause = nil
    guard pause.from <= now else { return }
    let tonight = Night(containing: now, in: calendar)
    let over = min(pause.until ?? now, now)
    for night in (-1...1).map({ tonight.adding($0, in: calendar) }) {
      guard let span = span(kept, night), span.unlock > pause.from, span.lock < over,
        kept.nights[night]?.why != .byHand
      else { continue }
      kept.lifted[night] = over
    }
  }

  /// The nights whose usual lock has begun keep it: new times are for after.
  private func keepBegun(_ kept: inout Kept, at now: Date) {
    let tonight = Night(containing: now, in: calendar)
    for night in (-1...1).map({ tonight.adding($0, in: calendar) }) {
      if let span = usualSpan(kept, night), span.lock <= now { kept.begun[night] = span }
    }
  }

  private func dropWaiting(_ kept: inout Kept, at now: Date) {
    if let last = kept.unlocks.last, now < last.opens { kept.unlocks.removeLast() }
  }
}
