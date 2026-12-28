import Foundation
import Promises
import Synchronization

/// A lock that keeps its word and touches nothing: every answer is worked out from what was asked and
/// the time. The daytime locks and places are kept and don't lock.
public final class StandInLock: LockPart {
  struct Tonight {
    var span: Span
    var why: Changed
    var before: (span: Span, why: Changed, at: Date)?
    var undoUntil: Date?
    var at: Date
    /// Locked by hand in hours that had been let go. Undo lets them go again.
    var wasLetGo = false
    /// Chosen hours that were over before this lock, which nobody skipped.
    var hoursOver: Span?
  }
  struct Unlock {
    let kind: UnlockKind
    let opens: Date
    var closes: Date
    let counted: Bool
    var hasNoTimer = false
  }
  struct Kept {
    var hours: UsualHours
    var rules = NightRules()
    var daytime: [DaytimeLock] = []
    var daytimeApps: [UUID: Int] = [:]
    var deletedApps: (id: UUID, count: Int, until: Date)?
    /// Until midnight.
    var skipped: [UUID: Date] = [:]
    var places: [SavedPlace] = []
    var records: [NightRecord]
    /// New hours saved during a lock, and when they start.
    var next: (hours: UsualHours, from: Date)?
    /// Nights that keep the times they began with, whatever is saved after.
    var begun: [Night: Span] = [:]
    /// When a night that a pause had hidden came back.
    var lifted: [Night: Date] = [:]
    var nights: [Night: Tonight] = [:]
    /// When a lock last ended, or was let go because its hours had begun when they were set up or
    /// changed. One that would have begun before that is over.
    var ended = Date.distantPast
    /// Nights whose skip has run out.
    var over: Set<Night> = []
    /// Chosen before there were any times, a pause is part of setting up.
    var pause: (why: PauseReason, from: Date, until: Date?, at: Date, isSettingUp: Bool)?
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
    var first = Kept(hours: hours, records: nights, apps: apps)
    if let example = StandInDaytime.of(person) {
      first.daytime = [example.lock]
      first.places = [example.place]
      first.daytimeApps = [example.lock.id: 3]
    }
    kept = Mutex(first)
    calendar = person.calendar
  }

  public func usual() -> UsualHours? { kept.withLock { $0.isSetUp ? $0.hours : nil } }
  public func rules() -> NightRules { kept.withLock { $0.rules } }
  public func daytime() -> [DaytimeLock] { kept.withLock { $0.daytime } }
  public func places() -> [SavedPlace] { kept.withLock { $0.places } }
  public func nights() -> [NightRecord] { kept.withLock { $0.records } }

  /// Shows a page in a state a real lock reaches on its own, such as `.broken`. Nil goes back.
  public func pretend(_ state: LockState?) { kept.withLock { $0.pretend = state } }

  /// Skips tonight as they would, so that everything read from the skip is there. False when the
  /// lock wouldn't take it, as inside its own hours.
  public func skip(at now: Date) -> Bool {
    kept.withLock { answer(.skipTonight, &$0, at: now).status.state == .skipped }
  }

  /// iPhone takes no new timer: nothing unlocks but "It's urgent", which then can't lock again.
  public func refuseTimers(_ refuses: Bool) { kept.withLock { $0.refusesTimers = refuses } }

  public func status(at now: Date) -> LockStatus {
    // A copy, so asking about tomorrow changes nothing today.
    var kept = kept.withLock { $0 }
    settle(&kept, at: now)
    return status(kept, at: now)
  }

  /// What was waiting for a time that has come.
  private func settle(_ kept: inout Kept, at now: Date) {
    if [kept.next?.from, kept.nextApps?.from].contains(where: { $0.map { $0 <= now } ?? false }) {
      startWhatWaited(&kept)
    }
    for (night, one) in kept.nights where one.span.unlock <= now {
      // A skip is of its own night, and ends no other that's already on.
      if one.why == .skipped {
        kept.over.insert(night)
      } else {
        kept.ended = max(kept.ended, one.span.unlock)
      }
      forget(night, &kept, at: now)
    }
    if let ending = kept.ending, ending.at <= now {
      let before = kept.nights[ending.night]?.before
      kept.nights[ending.night] = before.map { Tonight(span: $0.span, why: $0.why, at: $0.at) }
      kept.ending = nil
      startWhatWaited(&kept)
      letGo(&kept, at: ending.at)
    }
  }

  /// What was saved during a lock starts when it ends, however it ends.
  func startWhatWaited(_ kept: inout Kept) {
    if let next = kept.next { kept.hours = next.hours }
    if let next = kept.nextApps { kept.apps = next.count }
    (kept.next, kept.nextApps) = (nil, nil)
  }

  // MARK: What's true at a moment

  /// The lock that's on, or the next one, looking a week ahead. Two nights can overlap for someone who
  /// sleeps by day or has just changed their hours: the one that came on first stays on until it ends,
  /// and of two that come on together, the one that ends later.
  func lock(_ kept: Kept, at now: Date) -> (night: Night, span: Span)? {
    guard kept.isSetUp else { return nil }
    let tonight = Night(containing: now, in: calendar)
    let ahead = (-1...8).compactMap { days -> (night: Night, span: Span)? in
      let night = tonight.adding(days, in: calendar)
      return whatIsLeft(of: night, kept, at: now).map { (night, $0) }
    }
    func first(_ a: (night: Night, span: Span), _ b: (night: Night, span: Span)) -> Bool {
      (since(kept, a), b.span.unlock) < (since(kept, b), a.span.unlock)
    }
    return ahead.filter { $0.span.contains(now) }.min(by: first) ?? ahead.min(by: first)
  }

  /// A night's lock with a pause taken out of it. Nil when nothing of it is left.
  private func whatIsLeft(of night: Night, _ kept: Kept, at now: Date) -> Span? {
    guard let whole = span(kept, night), whole.unlock > now,
      whole.lock > kept.ended || isAskedFor(kept, night),
      kept.nights[night] != nil || !kept.over.contains(night)
    else { return nil }
    guard let pause = kept.pause, whole.unlock > pause.from,
      pause.until.map({ whole.lock < $0 }) ?? true,
      kept.nights[night].map({ $0.at < pause.at }) ?? true
    else {
      // Come back with under 15 minutes left, it isn't worth it.
      let back = kept.lifted[night] ?? whole.lock
      return whole.unlock.timeIntervalSince(max(back, whole.lock)) >= 900 ? whole : nil
    }
    // A pause that ends inside the night locks from there on.
    guard let until = pause.until, whole.unlock.timeIntervalSince(until) >= 900 else { return nil }
    return Span(lock: until, unlock: whole.unlock)
  }

  /// When apps really locked: a night that came back in the middle has its usual span.
  private func since(_ kept: Kept, _ on: (night: Night, span: Span)) -> Date {
    max(kept.lifted[on.night] ?? on.span.lock, on.span.lock)
  }

  /// "Lock now", at the very moment the hours it's in were let go.
  private func isAskedFor(_ kept: Kept, _ night: Night) -> Bool {
    kept.nights[night].map { $0.why == .byHand && $0.at == kept.ended } ?? false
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
    let state = kept.pretend ?? state(kept, next, at: now)
    let hoursOver = kept.nights.values.first {
      $0.hoursOver != nil && now < $0.span.unlock
    }?.hoursOver
    return LockStatus(
      state, span: next?.span, apps: kept.apps,
      unlocksLeft: left(kept, at: now), version: 0, tonight: changed, waiting: waiting,
      hasNoTimerToLock: kept.unlocks.last.map {
        $0.hasNoTimer && $0.opens <= now && now < $0.closes
      } ?? false,
      daytimeApps: Dictionary(
        kept.daytime.map { ($0.id, kept.daytimeApps[$0.id] ?? kept.apps) },
        uniquingKeysWith: { $1 }),
      skippedToday: Set(kept.daytime.map(\.id)).filter {
        kept.skipped[$0].map { now < $0 } == true
      },
      next: kept.pretend == nil ? self.next(kept, at: now) : nil,
      hoursOver: state == .skipped ? hoursOver : nil, isNightsOwn: isOn(state, next?.span, at: now))
  }

  /// Someone can have unlocked for a while before the lock time, and then the night hasn't begun.
  private func isOn(_ state: LockState, _ span: Span?, at now: Date) -> Bool {
    switch state {
    case .locked, .waiting, .overdue: true
    case .unlocked: span.map { $0.lock <= now } ?? true
    default: false
    }
  }

  /// The night after the one that's on, or the one to come.
  private func next(_ kept: Kept, at now: Date) -> NextLock? {
    var kept = kept
    var from = now
    if let ending = kept.ending {
      from = ending.at
      settle(&kept, at: from)
    } else if let on = lock(kept, at: now), on.span.contains(now) {
      from = on.span.unlock
      kept.ended = max(kept.ended, from)
      startWhatWaited(&kept)
    }
    let open = kept.unlocks.last.flatMap { now < $0.closes ? $0.closes : nil }
    for _ in 0..<10 {
      guard let found = lock(kept, at: from), found.span.lock < now + 8 * 86_400 else { return nil }
      let starts = max(found.span.lock, from, open ?? now)
      if found.span.unlock.timeIntervalSince(starts) >= 900 {
        return NextLock(starts: starts, ends: found.span.unlock)
      }
      from = found.span.unlock
      kept.ended = max(kept.ended, from)
    }
    return nil
  }

  private func state(_ kept: Kept, _ next: (night: Night, span: Span)?, at now: Date) -> LockState {
    guard kept.isSetUp else { return .notSetUp(.times) }
    if let next, next.span.contains(now) {
      if let ending = kept.ending, ending.night == next.night {
        return .waiting(opens: ending.at)
      }
      if let unlock = kept.unlocks.last, now < unlock.closes {
        return now < unlock.opens
          ? .waiting(opens: unlock.opens)
          : .unlocked(
            unlock.kind,
            locksAgain: willLock(kept, after: next, at: unlock.closes)
              ? unlock.closes : min(unlock.closes, next.span.unlock))
      }
      let tonight = kept.nights[next.night]
      let isEarly = isEarly(kept, next)
      return .locked(
        .init(
          since: since(kept, next), early: isEarly,
          undoUntil: tonight?.undoUntil.flatMap { $0 > now ? $0 : nil },
          morning: next.span.unlock.timeIntervalSince(now) <= 3600,
          locksAgain: isEarly ? locksAgain(kept, next, at: now) : nil))
    }
    if let unlock = kept.unlocks.last, unlock.opens <= now, now < unlock.closes,
      willLock(kept, after: nil, at: unlock.closes)
    {
      return .unlocked(unlock.kind, locksAgain: unlock.closes)
    }
    if let pause = kept.pause, pause.from <= now, pause.until.map({ now < $0 }) ?? true,
      !kept.nights.values.contains(where: {
        $0.why != .skipped && $0.at >= pause.at && $0.span.unlock > now
      })
    {
      return .paused(pause.why, until: pause.until)
    }
    let skipped = kept.nights.values.contains { tonight in
      tonight.why == .skipped && now < tonight.span.unlock
        && tonight.span.lock.timeIntervalSince(now) <= 86_400
    }
    return skipped ? .skipped : .open
  }

  /// Whether something is locked when 5 minutes are over: this lock, or the next one.
  private func willLock(_ kept: Kept, after on: (night: Night, span: Span)?, at end: Date) -> Bool {
    var kept = kept
    if let on {
      if on.span.unlock > end { return true }
      kept.ended = on.span.unlock
    }
    return lock(kept, at: end)?.span.contains(end) == true
  }

  // MARK: What a command does

  public func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    kept.withLock { answer(command, &$0, at: now) }
  }
  /// The same, on a copy.
  public func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    var kept = kept.withLock { $0 }
    if kept.pretend != nil, locksNow(command, kept, at: now) {
      // A state put there by hand has no history to carry out from, so the clock answers.
      kept.pretend = .locked(Locked(since: now))
      return .done(status(kept, at: now))
    }
    return answer(command, &kept, at: now)
  }

  private func locksNow(_ command: LockCommand, _ kept: Kept, at now: Date) -> Bool {
    // Only the button each of these states offers.
    let fits =
      switch (command, kept.pretend) {
      case (.lockNow, .due), (.useUsualTonight, .skipped), (.resume, .paused): true
      default: false
      }
    return fits && lock(kept, at: now)?.span.contains(now) == true
  }

  private func answer(_ command: LockCommand, _ kept: inout Kept, at now: Date) -> LockAnswer {
    settle(&kept, at: now)
    let wasOn = lock(kept, at: now)?.span.contains(now) == true
    let refusal = carryOut(command, &kept, at: now)
    switch command {
    case .lockNow, .resume, .useUsualTonight: break
    default: if !wasOn { letGo(&kept, at: now) }
    }
    let after = status(kept, at: now)
    if let refusal { return .refused(refusal, after) }
    var waits = after.waiting != nil
    if case .choose = command { waits = waits || kept.nextApps != nil }
    return waits ? .fromMorning(after) : .done(after)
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
      if let id {
        kept.daytimeApps[id] = apps.count
        return nil
      }
      if isOn, let next {
        kept.nextApps = (apps.count, next.span.unlock)
      } else {
        kept.apps = apps.count
      }
    case .refresh(let apps, let id):
      if id == nil { kept.apps = apps.count }
    case .unlock(let kind):
      guard isOn else { return .notLocked }
      // One at a time, but "It's urgent" gets the whole time again.
      if kind == .fiveMinutes, let open = kept.unlocks.last, open.opens <= now, now < open.closes {
        return nil
      }
      if kind == .fiveMinutes {
        guard !kept.refusesTimers else { return .timerRefused }
        guard left(kept, at: now) != 0 else { return .noUnlocksLeft }
        let opens = now.addingTimeInterval(60)
        kept.unlocks.append(
          .init(
            kind: kind, opens: opens, closes: opens.addingTimeInterval(300),
            // Not in the last minutes, when it would have opened anyway.
            counted: willLock(kept, after: next, at: opens + 300)))
      } else {
        openNow(&kept, for: 300, at: now)
      }
    case .unlockForHelp:
      if isOn || willLock(kept, after: nil, at: now + 3600) {
        kept.ending = nil
        openNow(&kept, for: 3600, at: now)
      }
    case .keepLocked:
      kept.ending = nil
      dropWaiting(&kept, at: now)
    case .lockAgain:
      guard let open = kept.unlocks.last, open.opens <= now, now < open.closes,
        // The hour of help ends whether or not anything locks.
        isOn || open.closes.timeIntervalSince(open.opens) >= 3600
          || willLock(kept, after: nil, at: open.closes)
      else { return isOn ? .alreadyLocked : .notLocked }
      kept.unlocks[kept.unlocks.count - 1] = .init(
        kind: open.kind, opens: open.opens, closes: now,
        counted: open.counted && now.timeIntervalSince(open.opens) > 120)
    case .imUp:
      guard isOn, let next, next.span.unlock.timeIntervalSince(now) <= 3600 else {
        return isOn ? .tooEarly : .notLocked
      }
      kept.ended = now
      forget(next.night, &kept, at: now)
      // The 5 minutes someone asked for are theirs, also when the lock is over.
      dropWaiting(&kept, at: now)
      startWhatWaited(&kept)
    case .pause(let why, let until):
      let isSettingUp = !kept.isSetUp || kept.pause?.isSettingUp == true
      lift(&kept, at: now)
      kept.pause = (why, isOn ? next?.span.unlock ?? now : now, until, now, isSettingUp)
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
    case .setRules(let rules): kept.rules = rules
    case .saveDaytime(let lock):
      guard isLongEnough(lock.from, lock.to) else { return .tooShort }
      kept.daytime.removeAll { $0.id == lock.id }
      kept.daytime.append(lock)
      if let gone = kept.deletedApps, gone.id == lock.id, now < gone.until {
        kept.daytimeApps[lock.id] = gone.count
        kept.deletedApps = nil
      }
    case .deleteDaytime(let id):
      let noon = Night(containing: now, in: calendar).adding(1, in: calendar)
        .date(at: .init(12), in: calendar)
      kept.deletedApps = kept.daytimeApps[id].map { (id, $0, noon ?? now) }
      kept.daytimeApps[id] = nil
      kept.daytime.removeAll { $0.id == id }
    case .skipDaytimeToday(let id):
      kept.skipped[id] = calendar.date(
        byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
    case .unskipDaytime(let id): kept.skipped[id] = nil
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
        kept.nights[night].map({ $0.at < pause.at }) ?? true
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

  /// The longer end wins.
  private func openNow(_ kept: inout Kept, for seconds: TimeInterval, at now: Date) {
    dropWaiting(&kept, at: now)
    let closes = now + seconds
    if let open = kept.unlocks.last, closes < open.closes { return }
    kept.unlocks.append(
      .init(
        kind: .urgent, opens: now, closes: closes, counted: false, hasNoTimer: kept.refusesTimers))
  }

  private func dropWaiting(_ kept: inout Kept, at now: Date) {
    if let last = kept.unlocks.last, now < last.opens { kept.unlocks.removeLast() }
  }
}
