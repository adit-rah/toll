import Foundation
import Promises

/// "It's urgent" when the lock couldn't be asked. The timer that locks again is all that's left of it,
/// and its name says when. Whoever looks at the lock next takes it from there.
extension LockBook {
  static let wayOutName = "wayout."

  /// In every shape iPhone might take, the usual one first. It runs as long as any lock can, so the
  /// first use of the phone after it locks them.
  package static func wayOutTimers(until end: Date, in calendar: Calendar) -> [LockTimer] {
    lockAgainTimers(
      "\(wayOutName)\(Int(end.timeIntervalSince1970))", at: end, until: end + LockNumbers.longest,
      in: calendar)
  }

  static func endOfWayOut(_ timer: String) -> Date? {
    guard timer.hasPrefix(wayOutName) else { return nil }
    let end = timer.dropFirst(wayOutName.count).prefix { $0 != "." }
    return Int(end).map { Date(timeIntervalSince1970: TimeInterval($0)) }
  }

  /// Its name when it's the one that called: iPhone sometimes answers a program it just woke with an
  /// empty list, and it has to be stopped all the same.
  static func wayOut(calling wake: LockWake) -> [String] {
    guard case .timer(let name, _) = wake, endOfWayOut(name) != nil else { return [] }
    return [name]
  }

  /// Its call can come just before its time, as every timer's can.
  static func meant(byWayOut wake: LockWake, at now: Date) -> Date {
    guard case .timer(let name, _) = wake, let end = endOfWayOut(name),
      now < end, end <= now + LockNumbers.justBefore
    else { return now }
    return end
  }

  /// Each once, also when its timer couldn't be stopped after. `ahead` is how far the clock was set on
  /// since the last look. `now` is what the clock says as they're taken, not when this look began: a
  /// look that was stuck may be why someone came this way.
  mutating func takeWayOuts(_ there: Set<String>, ahead: TimeInterval, id: UUID, at now: Date) {
    for told in there.compactMap(Self.endOfWayOut).sorted() where !wayOuts.contains(told) {
      // Nothing says whether the tap came before the clock was set. Open for longer is the lesser wrong.
      takeWayOut(until: told <= now ? told + ahead : told, id: id, at: now)
      wayOuts.append(told)
    }
    wayOuts = wayOuts.filter { now < $0 + LockNumbers.longest }.suffix(LockNumbers.timers)
  }

  private mutating func takeWayOut(until told: Date, id: UUID, at now: Date) {
    // Later than any that began by now: the clock was set back since.
    let end = min(told, now + LockNumbers.unlocked)
    let opens = end - LockNumbers.unlocked
    // The lock's own "It's urgent" came through after all, at the same tap.
    if let open = unlock, open.isOpen, open.kind == .urgent,
      open.locksAgain >= end - LockNumbers.wait
    {
      unlock?.locksAgain = max(open.locksAgain, end)
      return
    }
    // After the night's end it's no unlock of it: nothing had opened them yet.
    if let on = night, on.since <= opens, opens < on.span.unlock, let had = note?.unlockedAt,
      !had.contains(where: { isSame($0, opens) })
    {
      note?.unlockedAt.append(opens)
      note?.urgent += 1
    }
    guard now < end else { return }
    unlock = Unlock(id: id, kind: .urgent, opens: opens, locksAgain: end, isOpen: true)
  }

  /// How far the clock was set on since the last look, by the phone's own seconds.
  func isAhead(_ reading: LockReading, at now: Date) -> TimeInterval {
    guard case .by(let seconds) = clock?.moved(at: now, reading.ticks) else { return 0 }
    return max(0, seconds)
  }

  private func isSame(_ one: Date, _ other: Date) -> Bool {
    abs(one.timeIntervalSince(other)) < LockNumbers.wait
  }
}

extension LockRun {
  /// Someone used the way out while this look was going on, and it has just shut their apps again.
  func isOpenedMeanwhile(_ there: Set<String>) -> Bool {
    phone.runningTimers().contains {
      LockBook.endOfWayOut($0) != nil && !there.contains($0)
    }
  }
}
