import Foundation
import Promises

/// What happened tonight, while it's still going on. It becomes a `NightRecord` when the night is over.
struct NightNote: Codable, Equatable, Sendable {
  var night: Night
  var planned: Span?
  var lockedAt: Date?
  var start: NightRecord.Start?
  var from: Doorway?
  var unlocks = 0
  var urgent = 0
  var unlockedAt: [Date] = []
  var firstUse: Date?
  /// It was due while the phone was in use, and something kept it from locking.
  var blocked = false
  var whyNotDue: NightRecord.WhyNotDue?
  var end: NightRecord.End?
  /// The last locked app whose button asked for more time.
  var asked: Asked?
  /// How many of `unlocks` came from each. It goes with this note in the morning, and the night's
  /// record has only the highest number.
  var askedFrom: [String: Int]?

  struct Asked: Codable, Equatable, Sendable {
    var mark: String
    var at: Date
  }

  /// Which app the unlock that's asked for now came from. It's used once.
  mutating func takeAsked(at now: Date) -> String? {
    defer { asked = nil }
    guard let asked, (0...LockNumbers.askedLasts).contains(now.timeIntervalSince(asked.at)) else {
      return nil
    }
    return asked.mark
  }

  mutating func count(_ unlock: Unlock, by step: Int) {
    unlocks = max(0, unlocks + step)
    guard let from = unlock.from else { return }
    var all = askedFrom ?? [:]
    all[from, default: 0] += step
    askedFrom = all.filter { $0.value > 0 }
  }

  mutating func shift(by seconds: TimeInterval) {
    planned = planned?.moved(by: seconds)
    lockedAt = lockedAt.map { $0 + seconds }
    unlockedAt = unlockedAt.map { $0 + seconds }
    firstUse = firstUse.map { $0 + seconds }
    if let at = asked?.at { asked?.at = at + seconds }
  }
}

extension LockBook {
  /// How a lock that starts now began, against when it was due.
  func start(of due: Due, at now: Date, _ wake: LockWake) -> NightRecord.Start {
    let dueAt = max(due.span.lock, freeUntil ?? .distantPast, setUpAt ?? .distantPast)
    let late = now.timeIntervalSince(dueAt)
    if late <= LockNumbers.onTime { return .onTime }
    if wake.isStart, note?.blocked != true { return .firstUse }
    return .late(minutes: Int(late / 60))
  }

  /// Someone can open the app a moment before iPhone gives the timer's first look. Then the phone had
  /// lain unused, and the lock wasn't late.
  mutating func hearFirstLook(at now: Date, _ wake: LockWake) {
    guard wake.isStart, let note, note.blocked == false, let locked = note.lockedAt,
      case .late = note.start, now.timeIntervalSince(locked) <= LockNumbers.onTime
    else { return }
    self.note?.start = .firstUse
    self.note?.firstUse = locked
  }

  func end(of span: Span, at now: Date, _ wake: LockWake) -> NightRecord.End {
    let late = now.timeIntervalSince(span.unlock)
    if late <= LockNumbers.onTime || wake.isStart { return .onTime }
    // Opening the app can be the first use of the day. Pressing a button on a locked app isn't.
    return wake == .app || wake == .place ? .cantTell : .late(minutes: Int(late / 60))
  }

  /// Writes down every night that's over and isn't yet, oldest first.
  mutating func record(at now: Date, in calendar: Calendar) {
    guard isSetUp, let setUpAt else { return }
    let today = Night(containing: now, in: calendar)
    let kept = LockNumbers.nightsKept
    var night =
      recorded?.adding(1, in: calendar) ?? Night(containing: setUpAt, in: calendar)
    night = max(night, today.adding(-kept, in: calendar))
    while night <= today, self.night?.night != night {
      let chosen = tonight.flatMap { $0.night == night ? $0 : nil }
      let span =
        note.flatMap { $0.night == night ? $0.planned : nil }
        ?? chosen?.span ?? usualSpan(night, in: calendar)
      let isOver =
        span.map { $0.unlock <= now || (ended.map { $0.night >= night } ?? false) }
        ?? (night < today)
      guard isOver else { return }
      // The lock before this one may have told it already.
      if nights.last.map({ $0.night < night }) ?? true {
        nights.append(record(of: night, planned: span, chosen))
      }
      recorded = night
      if note?.night == night { note = nil }
      if tonight?.night == night { forgetTonight(at: now, in: calendar) }
      night = night.adding(1, in: calendar)
    }
    nights = nights.suffix(kept)
  }

  /// What someone chose is instead of the night's usual lock, so that one doesn't come after it. That
  /// also goes for a choice that never locked anything, in a pause or with the phone off, and for a skip
  /// of a lock cut short, or when the usual times have been changed to end later since.
  private mutating func forgetTonight(at now: Date, in calendar: Calendar) {
    guard let chosen = tonight else { return }
    past.choices = Past.adding(chosen, to: past.choices)
    tonight = nil
    // Their hours were over before the usual ones began.
    if let usual = usualAfter(chosen, in: calendar), usual.unlock > now {
      tonight = Tonight(
        night: chosen.night, span: usual, why: .skipped, at: now,
        hoursOver: chosen.isSkipped ? chosen.hoursOver : chosen.span)
      return
    }
    let over = max(chosen.span.unlock, usual(for: chosen, in: calendar)?.lock ?? .distantPast)
    if ended.map({ $0.at < over }) ?? true {
      ended = Ended(night: chosen.night, at: min(now, over))
    }
  }

  /// The usual lock that doesn't come after hours chosen for one night, or skipped, that are over first.
  func usualAfter(_ chosen: Tonight, in calendar: Calendar) -> Span? {
    usual(for: chosen, in: calendar).flatMap { $0.lock > chosen.span.unlock ? $0 : nil }
  }

  private func usual(for chosen: Tonight, in calendar: Calendar) -> Span? {
    usualSpan(chosen.night, in: calendar).flatMap {
      isInstead(chosen.span, of: $0, within: LockNumbers.earliest + LockNumbers.movedSince)
        ? $0 : nil
    }
  }

  /// "Lock now", in a night that was let go, and may be written down as such: it has a lock after all.
  mutating func tellAgain(_ night: Night, in calendar: Calendar) {
    if ended?.night == night { ended?.night = night.adding(-1, in: calendar) }
    let wasTold = nights.last?.night == night && nights.last?.locked == false
    let isEarlier =
      recorded == nil && setUpAt.map { Night(containing: $0, in: calendar) > night } == true
    guard wasTold || isEarlier else { return }
    if wasTold { nights.removeLast() }
    recorded = night.adding(-1, in: calendar)
  }

  private func record(of night: Night, planned: Span?, _ chosen: Tonight?) -> NightRecord {
    let note = note.flatMap { $0.night == night ? $0 : nil }
    if let note, let start = note.start {
      return NightRecord(
        night: night, planned: planned, start: start, end: note.end ?? .cantTell,
        unlocks: note.unlocks, urgent: note.urgent, version: LockNumbers.version, from: note.from,
        unlockedAt: note.unlockedAt, firstUse: note.firstUse,
        sameOne: note.askedFrom?.values.max())
    }
    let why = whyNotDue(planned, chosen, note)
    return NightRecord(
      night: night, planned: planned,
      start: why != nil ? .notDue : note?.blocked == true ? .never : .cantTell,
      end: why != nil ? .notDue : .cantTell, version: LockNumbers.version, whyNotDue: why)
  }

  private func whyNotDue(_ planned: Span?, _ chosen: Tonight?, _ note: NightNote?)
    -> NightRecord.WhyNotDue?
  {
    if let why = note?.whyNotDue { return why }
    guard let planned else { return .noLockThatDay }
    if chosen?.isSkipped == true { return .skipped }
    if let pause, pause.from < planned.unlock, pause.until.map({ $0 >= planned.unlock }) ?? true {
      return pause.why.whyNotDue
    }
    if let setUpAt, planned.lock < setUpAt { return .notSetUp }
    return nil
  }
}

extension PauseReason {
  var whyNotDue: NightRecord.WhyNotDue {
    switch self {
    case .chosen: .paused
    case .ill: .ill
    case .away: .away
    }
  }
}
