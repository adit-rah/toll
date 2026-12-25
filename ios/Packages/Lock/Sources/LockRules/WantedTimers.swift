import Foundation
import Promises

extension LockBook {
  /// Everything to wake for, the most needed first: what unlocks, then what locks, then the daytime.
  /// Never more than iPhone allows.
  func wantedTimers(at now: Date, in calendar: Calendar) -> [LockTimer] {
    guard usual != nil || !daytime.isEmpty || isAnythingOn else { return [] }
    let nights = nightPatterns.map { ($0.lock, $0.unlock) }
    let days = daytimePatterns.map { ($0.from, $0.to) }
    let patterns =
      nights.map { daily("night", $0.0, $0.1, secondLook: LockNumbers.secondLook) }
      + days.map { daily("day", $0.0, $0.1, secondLook: LockNumbers.secondLook) }
    let one = theOneChanged(at: now, in: calendar)

    // The night's first: it gives way to nothing.
    var ends = [night?.span.unlock ?? one?.unlock].compactMap { $0 }
    for end in Set(daytimeOn.map(\.span.unlock)).sorted() where !ends.contains(end) {
      ends.append(end)
    }
    if !timers.isUnsure {
      ends.removeAll { end in patterns.contains { $0.frees(end, in: calendar) } }
    }

    var all = ends.prefix(1 + LockNumbers.daytimePatterns).map { endTimer($0, in: calendar) }
    all += nights.map { check("check", after: $0.1) }
    all += relock(in: calendar)
    if let one { all.append(once("tonight", one, in: calendar, LockNumbers.secondLook, at: now)) }
    all += patterns.prefix(nights.count)
    if let unlock, !unlock.isOpen {
      let span = Span(lock: unlock.opens, unlock: unlock.opens + LockNumbers.shortest)
      all.append(once("wait.\(unlock.name)", span, in: calendar))
    }
    all.append(
      LockTimer(
        name: Self.middayName,
        hours: .daily(
          from: .init(minutes: LockNumbers.middayFrom),
          to: .init(minutes: LockNumbers.middayFrom + LockNumbers.middayMinutes))))
    all += days.map { check("daycheck", after: $0.1) }
    all += patterns.dropFirst(nights.count)
    return Array(all.prefix(LockNumbers.timers))
  }

  func endTimer(_ end: Date, in calendar: Calendar) -> LockTimer {
    once("end", Span(lock: end, unlock: end + LockNumbers.endCheck), in: calendar)
  }

  static let retryName = "retry."
  package static let middayName = "midday"
  /// How each of its timers begins. One that's running says there was a lock here.
  static let timerNames = [
    "night.", "day.", "check.", "daycheck.", "tonight.", "end.", "wait.", "relock.", middayName,
    retryName,
  ]
  package static func isTimer(_ name: String) -> Bool {
    timerNames.contains { name.hasPrefix($0) }
  }
  /// For when nothing could be read: in a few minutes, or at the first use of the phone after that.
  static func retry(at now: Date, in calendar: Calendar) -> LockTimer {
    // One that began in the past would call at once, and again, for an hour.
    let at = calendar.timeZone.saidOnce(from: now + LockNumbers.retry, by: LockNumbers.shortest)
    return LockBook().once(
      "retry", Span(lock: at, unlock: at + LockNumbers.endCheck), in: calendar)
  }

  /// The night's own hours, at most 3 kinds.
  var nightPatterns: [UsualHours.Hours] { usual?.patterns ?? [] }
  var daytimePatterns: [DaytimeLock.Hours] {
    Array(
      Set(daytime.filter(\.on).map(\.hours))
        .sorted { ($0.from, $0.to) < ($1.from, $1.to) }.prefix(LockNumbers.daytimePatterns))
  }

  /// Tonight's lock, when no usual one says the same: chosen for tonight, cut short by a pause, or
  /// begun in another time zone. Also when the clock says its lock time twice, because the night's own
  /// timer may mean the second.
  private func theOneChanged(at now: Date, in calendar: Calendar) -> Span? {
    let due =
      night.map { Due(night: $0.night, span: $0.span) } ?? due(at: now, in: calendar)
      ?? next(after: now, in: calendar)
    guard let due,
      due.span != usualSpan(due.night, in: calendar) || calendar.timeZone.saysTwice(due.span.lock),
      due.span.seconds >= LockNumbers.shortest
    else { return nil }
    return due.span
  }

  /// From when apps lock again to when they'd unlock anyway, so the first use of the phone after it,
  /// a restart included, locks them.
  private func relock(in calendar: Calendar) -> [LockTimer] {
    guard let unlock, let last = endAfterUnlock(in: calendar) else { return [] }
    let end = max(last, unlock.locksAgain + LockNumbers.shortest)
    return [
      once("relock.\(unlock.name)", Span(lock: unlock.locksAgain, unlock: end), in: calendar)
    ]
  }

  /// What has to be running before this unlock may open anything: the timer that ends it, and the one
  /// that begins it when there's a wait.
  func unlockIsSafe(at now: Date, in calendar: Calendar) -> Bool {
    guard let unlock else { return true }
    return wantedTimers(at: now, in: calendar).allSatisfy {
      !$0.name.contains(unlock.name) || timers.isRunning($0.name)
    }
  }

  /// Something that wakes the lock at the end of this span is running, and still will be after this
  /// look: what isn't wanted any more is about to be stopped.
  func isFreed(_ span: Span, at now: Date, in calendar: Calendar) -> Bool {
    wantedTimers(at: now, in: calendar).contains {
      $0.frees(span.unlock, in: calendar) && timers.isRunning($0.name)
        && (!timers.isUnsure || $0.isAhead(of: now))
    }
  }

  private func daily(_ kind: String, _ from: TimeOfDay, _ to: TimeOfDay, secondLook: Int? = nil)
    -> LockTimer
  {
    LockTimer(
      name: "\(kind).\(from.digits)-\(to.digits)", hours: .daily(from: from, to: to),
      secondLook: secondLook)
  }

  private func check(_ kind: String, after end: TimeOfDay) -> LockTimer {
    daily(kind, end.adding(1), end.adding(1 + LockNumbers.checkMinutes))
  }

  /// The name holds the local time and how far that is from Greenwich, so after a flight, or with a
  /// clock that was set, it's a new timer. An unlock's holds its id too: stopping the last one's can't stop
  /// this one's. Around an hour that comes twice, two ends can share both times, and only the second look
  /// tells them apart.
  func once(
    _ kind: String, _ span: Span, in calendar: Calendar, _ secondLook: Int? = nil,
    at now: Date = .distantPast
  ) -> LockTimer {
    let (span, look) = span.saidOnce(in: calendar.timeZone, at: now)
    let ends = [span.lock, span.unlock].map { date in
      let parts = calendar.dateComponents([.day, .hour, .minute, .second], from: date)
      return [parts.day, parts.hour, parts.minute, parts.second].map { "\($0 ?? 0)" }
        .joined(separator: ".")
    }
    let zone = calendar.timeZone.secondsFromGMT(for: span.lock) / 60
    return LockTimer(
      name: "\(kind).\(ends.joined(separator: "-")).\(zone)\(look.map { ".\($0)" } ?? "")",
      hours: .once(span),
      secondLook: look ?? secondLook)
  }
}

extension Unlock {
  var name: String { String(id.uuidString.prefix(8)) }
}

extension UsualHours {
  var patterns: [Hours] {
    Set(byWeekday.values.map { Hours(lock: $0.lock, unlock: $0.unlock) })
      .sorted { ($0.lock, $0.unlock) < ($1.lock, $1.unlock) }
      .prefix(LockNumbers.nightPatterns).map { $0 }
  }
}
