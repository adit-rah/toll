import Foundation
import Promises

/// "It's urgent" when the lock couldn't be asked. The timer that locks again is all that's left of it,
/// and its name says when. Whoever looks at the lock next takes it from there.
extension LockBook {
  static let wayOutName = "wayout."

  /// It runs as long as any lock can, so the first use of the phone after it locks them.
  package static func wayOutTimer(until end: Date, in calendar: Calendar) -> LockTimer {
    LockBook().once(
      "\(wayOutName)\(Int(end.timeIntervalSince1970))",
      Span(lock: end, unlock: end + LockNumbers.longest), in: calendar)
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

  static func endsOfWayOuts(_ there: Set<String>) -> [Date] {
    there.compactMap(endOfWayOut).sorted()
  }

  /// Its call can come just before its time, as every timer's can.
  static func meant(byWayOut wake: LockWake, at now: Date) -> Date {
    guard case .timer(let name, _) = wake, let end = endOfWayOut(name),
      now < end, end <= now + LockNumbers.justBefore
    else { return now }
    return end
  }

  /// Taken once, also when the timer couldn't be stopped after.
  mutating func takeWayOut(until told: Date, id: UUID, at now: Date) {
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
    if night != nil, let told = note?.unlockedAt, !told.contains(where: { isSame($0, opens) }) {
      note?.unlockedAt.append(opens)
      note?.urgent += 1
    }
    guard now < end else { return }
    unlock = Unlock(id: id, kind: .urgent, opens: opens, locksAgain: end, isOpen: true)
  }

  private func isSame(_ one: Date, _ other: Date) -> Bool {
    abs(one.timeIntervalSince(other)) < LockNumbers.wait
  }
}
