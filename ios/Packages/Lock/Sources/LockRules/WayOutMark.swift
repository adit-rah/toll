import Foundation
import Promises

/// A way out when the lock couldn't be asked, or its book couldn't be read or written. The timer that
/// locks again is all that's left of it, and its name says when. Whoever looks at the lock next takes it
/// from there.
extension LockBook {
  static let wayOutName = "wayout."
  /// After the time in the name, when it was a call for help, which has an hour.
  private static let forHelp = "help"
  /// When it was "I'm up", and then the name holds when that was said. No time of theirs ends it.
  private static let up = "up"

  /// In every shape iPhone might take, the usual one first. It runs as long as any lock can, so the
  /// first use of the phone after it locks them.
  package static func wayOutTimers(
    until end: Date, isForHelp: Bool = false, in calendar: Calendar
  ) -> [LockTimer] {
    lockAgainTimers(
      "\(wayOutName)\(Int(end.timeIntervalSince1970))\(isForHelp ? ".\(forHelp)" : "")", at: end,
      until: end + LockNumbers.longest, in: calendar)
  }

  /// For "I'm up". Its call comes minutes later, when the book may be read again.
  static func upTimers(at now: Date, in calendar: Calendar) -> [LockTimer] {
    let look = now + LockNumbers.retry
    return lockAgainTimers(
      "\(wayOutName)\(Int(now.timeIntervalSince1970)).\(up)", at: look,
      until: look + LockNumbers.endCheck, in: calendar)
  }

  /// A look that hung as they were let out can still shut one app with the call it had begun, and end right there.
  /// The next look opens it, and this makes one come.
  package static func lookSoon(after tap: Date, in calendar: Calendar) -> LockTimer {
    let at = calendar.timeZone.saidOnce(from: tap + LockNumbers.soonAfter, by: LockNumbers.shortest)
    return LockBook().once(
      soonName, Span(lock: at, unlock: at + LockNumbers.endCheck), in: calendar)
  }

  private static let soonName = "soon"
  static func isLookSoon(_ timer: String) -> Bool { timer.hasPrefix(soonName) }

  /// What its file says once the bare way out is done opening apps.
  package static func over(_ name: String) -> String { "\(name).\(done)" }
  package static func isOver(_ name: String) -> Bool { name.hasSuffix(".\(done)") }
  private static let done = "done"

  private static func isForHelp(_ timer: String) -> Bool { word(in: timer) == forHelp }
  private static func isUp(_ timer: String) -> Bool { word(in: timer) == up }
  private static func word(in timer: String) -> String? {
    timer.split(separator: ".").dropFirst(2).first.map(String.init)
  }

  /// When apps lock again after that way out, or after "I'm up" when the lock is next looked at, and the
  /// timers for it, each of which says which one it was.
  package static func timers(
    after way: LockCommand, tappedAt tap: Date, in calendar: Calendar
  ) -> (until: Date, [LockTimer]) {
    if way == .imUp { return (tap + LockNumbers.retry, upTimers(at: tap, in: calendar)) }
    let isForHelp = way == .unlockForHelp
    let end = endOfWayOut(
      tappedAt: tap, lasts: isForHelp ? LockNumbers.help : LockNumbers.unlocked)
    return (end, wayOutTimers(until: end, isForHelp: isForHelp, in: calendar))
  }

  /// Timers keep whole seconds.
  package static func endOfWayOut(
    tappedAt tap: Date, lasts: TimeInterval = LockNumbers.unlocked
  ) -> Date {
    Date(timeIntervalSince1970: (tap.timeIntervalSince1970 + lasts).rounded(.up))
  }

  /// The names in the file the bare way out leaves.
  package static func waysOut(_ file: String) -> [String] {
    file.split(separator: "\n").map(String.init)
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
  mutating func takeWayOuts(
    _ there: Set<String>, ahead: TimeInterval, id: UUID, at now: Date, in calendar: Calendar
  ) {
    // Only the night it was said in, and only when it could end that one.
    let ups = there.filter { Self.endOfWayOut($0) != nil && Self.isUp($0) }
    for told in ups.compactMap { Self.endOfWayOut($0) }.sorted() {
      let at = min(told + ahead, now)
      guard let on = night, on.since <= at + 1, at < on.span.unlock, !wayOuts.contains(told),
        getUp(at: at) != nil
      else { continue }
      // Too early for that, and nobody was there to say so. Then it's a way out like any other.
      takeWayOut(until: at + LockNumbers.unlocked, id: id, at: now)
      wayOuts.append(told)
    }
    let there = there.subtracting(ups)
    let forHelp = there.filter(Self.isForHelp)
    for told in there.subtracting(forHelp).compactMap { Self.endOfWayOut($0) }.sorted()
    where !wayOuts.contains(told) {
      // Nothing says whether the tap came before the clock was set. Open for longer is the lesser wrong.
      takeWayOut(until: told <= now ? told + ahead : told, id: id, at: now)
      wayOuts.append(told)
    }
    wayOuts = wayOuts.filter { now < $0 + (Self.isTakenBack($0) ? 0 : LockNumbers.longest) }
      .suffix(LockNumbers.timers)
    // Nothing is written down about these, not even that one was taken.
    let told = forHelp.compactMap { Self.endOfWayOut($0) }
      .filter { !wayOuts.contains(Self.takenBack($0)) }.max()
    guard let told, now < told else { return }
    unlockForHelp(id, until: min(told, now + LockNumbers.help), at: now, in: calendar)
  }

  /// Someone used a way out that this book doesn't know of yet.
  func hasUntaken(_ timers: [String], at now: Date) -> Bool {
    timers.contains { name in
      guard let told = Self.endOfWayOut(name) else { return false }
      if Self.isUp(name) {
        return !wayOuts.contains(told) && night.map { $0.since <= told + 1 } ?? false
      }
      if Self.isForHelp(name) {
        return now < told && (unlock?.locksAgain ?? .distantPast) < told
          && !wayOuts.contains(Self.takenBack(told))
      }
      return !wayOuts.contains(told)
    }
  }

  /// They locked their apps again within the hour of a call for help. Its mark may still come, from a disk that
  /// was stuck, and mustn't open them. This is all that says so, and it's gone with that hour. The others stay
  /// for longer, and are whole seconds.
  static func takenBack(_ end: Date) -> Date { end + 0.5 }
  private static func isTakenBack(_ end: Date) -> Bool {
    end.timeIntervalSince1970.truncatingRemainder(dividingBy: 1) != 0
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

extension LockPhone {
  /// Those that only a file says.
  package func waysOut() -> [String] {
    [wayOutBeside()].compactMap { $0 } + (bareWayOut().map(LockBook.waysOut) ?? [])
  }
}

extension LockRun {
  /// Someone used the way out while this look was going on, and it has just shut their apps again.
  func isOpenedMeanwhile(_ there: Set<String>) -> Bool {
    (phone.runningTimers() + phone.waysOut()).contains {
      LockBook.endOfWayOut($0) != nil && !there.contains($0)
    }
  }
}

extension LockRun {
  /// Says beside the book that this way out was used, so that the next look that can read it leaves apps
  /// open for as long as always, and for good after "I'm up".
  func leaveWayOut(_ command: LockCommand, _ spare: LockSpare?, at now: Date) {
    guard command.isWayOut else { return }
    let (_, timers) = LockBook.timers(after: command, tappedAt: now, in: calendar)
    if timers.contains(where: isSet) { return }
    // The same room as is made for a lock's own timer, and the same silence after a call for help.
    if command != .unlockForHelp, phone.runningTimers().contains(LockBook.middayName) {
      phone.stop([LockBook.middayName])
      if timers.contains(where: isSet) { return }
      _ = isSet(LockBook.midday)
    }
    guard var spare, let name = timers.first?.name else { return }
    spare.wayOut = name
    phone.write(spare)
  }

  /// A way out was used and its time isn't over, or an unlock was going on before the book was lost.
  func isOpenForNow(at now: Date) -> Bool {
    (phone.runningTimers() + phone.waysOut()).contains { name in
      LockBook.endOfWayOut(name).map { now < $0 } ?? name.hasPrefix(LockBook.relockName)
    }
  }
}
