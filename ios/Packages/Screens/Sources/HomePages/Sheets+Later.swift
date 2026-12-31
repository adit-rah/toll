import Foundation
import Pages
import Promises
import Words

/// Locking later tonight, or not at all.
extension TonightSheets {
  /// Why tonight can't be moved, or nil when it can.
  private static func noChange(_ id: PageID, _ now: Snapshot, _ words: TonightWords) -> Page? {
    switch now.lock.state {
    case .open:
      now.lock.outlook.willLock ? nil : said(id, words.nothingWillLock, nil, words)
    case .due:
      id == .skipTonight
        ? nil : said(id, words.tooLateToMove, words.lockTimeHasPassed, words)
    case .away: said(id, words.onlyHome, nil, words)
    // Not "you skipped it": hours chosen for one night end here too, and they look the same.
    case .skipped:
      said(
        id, words.noLockTonight, now.lock.next.map { words.nextLockAt(now.atWhen($0.starts)) },
        words)
    case .broken, .notSetUp: said(id, words.lockingIsOff, nil, words)
    case .paused: said(id, words.noLockTonight, whyPaused(now, words), words)
    case .locked, .waiting, .overdue: said(id, words.alreadyLocked, nil, words)
    case .unlocked: said(id, words.notLocked, words.appsAreUnlocked, words)
    }
  }

  /// The latest a "later" may be, counted from the usual time however many times it's asked.
  private static func latest(_ now: Snapshot, _ span: Span) -> Date {
    let usual = now.lock.tonight == .later ? now.usualLock(of: now.lockNight) : nil
    return (usual ?? span.lock).addingTimeInterval(LockCommand.latest)
  }

  /// The times that can be chosen by hand. Nil when there's no room left.
  static func laterWindow(_ now: Snapshot) -> ClosedRange<Date>? {
    guard let span = now.lock.span else { return nil }
    let step = Double(Numbers.timeStepMinutes) * 60
    let first = max(span.lock, now.now).addingTimeInterval(step)
    let last = min(latest(now, span), span.unlock.addingTimeInterval(-step))
    return first <= last ? first...last : nil
  }

  /// The wheel's time, on tonight. It may be outside what's allowed, and then nothing is saved.
  static func chosenTime(_ state: State, _ window: ClosedRange<Date>, _ now: Snapshot) -> Date {
    guard let wheel = state.later, let lock = now.lock.span?.lock else { return window.lowerBound }
    // What was chosen is a clock time, so it's read off the calendar: counting minutes from the
    // lock would move it on the night the clocks change.
    let night = Night(containing: lock, in: now.calendar)
    let times = [-1, 0, 1].compactMap {
      night.adding($0, in: now.calendar).date(at: wheel, in: now.calendar)
    }
    return times.min { abs($0.timeIntervalSince(lock)) < abs($1.timeIntervalSince(lock)) }
      ?? window.lowerBound
  }

  /// No later time is left tonight: why, in the lock's own terms.
  private static func nothingLeft(_ id: PageID, _ now: Snapshot, _ words: TonightWords) -> Page {
    var why = words.lockTimeHasPassed
    if let window = laterWindow(now),
      case .refused(let no, _) = now.answer(.lockLater(window.lowerBound))
    {
      why = words.refusal(no)
    }
    return said(id, words.tooLateToMove, why, words)
  }

  static func later(_ now: Snapshot, _ words: TonightWords) -> Page {
    if let no = noChange(.lockLater, now, words) { return no }
    guard let span = now.lock.span else { return said(.lockLater, words.notLocked, nil, words) }
    let choices = Numbers.laterChoices.compactMap { minutes -> Choice? in
      let time = span.lock.addingTimeInterval(Double(minutes) * 60)
      // Offered only if the lock would take it.
      guard time > now.now, time < span.unlock, now.after(.lockLater(time)) != nil else {
        return nil
      }
      return Choice(
        String(minutes), words.later(minutes), detail: words.atTime(now.clock(time)))
    }
    var rows: [Row] = []
    if let window = laterWindow(now), now.after(.lockLater(window.lowerBound)) != nil {
      rows.append(Row("choose", words.chooseATime, end: .opens(words.upToTwoHours)))
    }
    if now.after(.skipTonight) != nil { rows.append(Row("skip", words.shared.skipTonight)) }
    if choices.isEmpty, rows.isEmpty { return nothingLeft(.lockLater, now, words) }
    let lock = now.clock(span.lock)
    return Page(
      .lockLater, .above, wayOut: .back, title: words.laterQuestion, lead: words.locksAt(lock),
      parts: (choices.isEmpty
        ? [] : [.choices(id: "later", choices, chosen: [], many: false)])
        + (rows.isEmpty ? [] : [.rows(rows)]),
      main: PageButton("close", words.keep(lock), .main))
  }

  static func laterTime(_ state: State, _ now: Snapshot, _ words: TonightWords) -> Page {
    if let no = noChange(.lockLaterTime, now, words) { return no }
    guard let window = laterWindow(now), now.after(.lockLater(window.lowerBound)) != nil else {
      return nothingLeft(.lockLaterTime, now, words)
    }
    let chosen = chosenTime(state, window, now)
    let time = now.calendar.dateComponents([.hour, .minute], from: chosen)
    var parts: [Part] = [
      .timePicker(
        id: "time", name: words.lockTimeName,
        value: state.later ?? TimeOfDay(time.hour ?? 0, time.minute ?? 0))
    ]
    if chosen > window.upperBound { parts.append(.note(words.refusal(.tooMuchLater))) }
    if chosen < window.lowerBound { parts.append(.note(words.refusal(.tooLate))) }
    // The lock has the last word on a time: it counts two hours from the usual one, not from tonight's.
    var enabled = window.contains(chosen) && !state.justSent(now)
    if enabled, case .refused(let why, _) = now.answer(.lockLater(chosen)) {
      parts.append(.note(words.refusal(why)))
      enabled = false
    }
    return Page(
      .lockLaterTime, .list, wayOut: .back, title: words.chooseATime, lead: words.upToTwoHours,
      parts: parts, main: PageButton("save", words.shared.save, .main, enabled: enabled))
  }

  static func skip(_ state: State, _ now: Snapshot, _ words: TonightWords) -> Page {
    if let no = noChange(.skipTonight, now, words) { return no }
    if now.lock.isNight { return said(.skipTonight, words.skipBeforeLockTime, nil, words) }
    guard let after = now.after(.skipTonight) else {
      let why: Phrase? =
        if case .refused(let why, _) = now.answer(.skipTonight) { words.refusal(why) } else { nil }
      return TonightSheets.said(.skipTonight, words.shared.tonight, why, words)
    }
    var said =
      after.next.map { words.stayUnlockedUntil(now.day($0.starts), now.clock($0.starts)) }
      ?? words.nothingElseLocks
    if let alarm = now.ring(after: now.lockNight) {
      said = "\(said) \(words.alarmRings(now.clock(alarm)))"
    }
    let lead = Phrase(said)
    return Page(
      .skipTonight, .above, wayOut: .back, title: words.skipQuestion, lead: lead,
      // The filled button is the one that keeps the lock, here as on every page.
      main: PageButton("close", words.keepTonight, .main),
      others: [
        PageButton("skip-now", words.shared.skipTonight, .outline, enabled: !state.justSent(now))
      ])
  }
}
