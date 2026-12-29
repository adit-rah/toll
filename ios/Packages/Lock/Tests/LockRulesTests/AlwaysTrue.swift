import Foundation
import Promises

@testable import LockRules

extension Lived {
  private var hasFile: Bool {
    switch phone.peek() {
    case .book, .newer: true
    default: false
    }
  }

  /// What must hold after every wake, whatever happened before it. Nil when all of it does.
  func broken() -> String? {
    let book = book
    let status = status
    if phone.timers.count > 20 { return "\(phone.timers.count) timers" }
    if phone.refusedForRoom > 0 { return "no room for a timer" }
    if let one = phone.refusedAsWrong.first { return "a timer no iPhone takes: \(one)" }
    if status.isLocked != isShut { return "says \(status.state) and it's \(phone.shield)" }
    // Then only a lost file's lock is still on, to the end that was written beside it.
    if !phone.canWrite || !hasFile {
      guard isShut else { return nil }
      guard let end = status.span?.unlock else {
        return phone.timers.keys.contains { $0.hasPrefix("check.") || $0.hasPrefix("end.") }
          ? nil : "nothing unlocks"
      }
      if now >= end { return "locked past its end" }
      return phone.timers.values.contains { $0.timer.frees(end, in: calendar) }
        ? nil : "nothing unlocks at \(end)"
    }
    switch status.state {
    case .due: return "due, and it isn't locked"
    case .overdue: return "overdue, and it isn't open"
    default: break
    }
    if phone.shut != book.shut {
      return "the wrong apps are locked"
    }
    if phone.saved == .book, phone.oldShut { return "two locks at once" }
    let on = [book.night?.span].compactMap { $0 } + book.daytimeOn.map(\.span)
    for span in on {
      if now >= span.unlock { return "locked past \(span.unlock)" }
      if span.unlock.timeIntervalSince(span.lock) > 14 * 3600 { return "over 14 hours" }
    }
    if isShut {
      if on.isEmpty { return "locked by nothing" }
      for span in on
      where !phone.timers.values.contains(where: { $0.timer.frees(span.unlock, in: calendar) }) {
        return "nothing unlocks at \(span.unlock)"
      }
    } else if phone.access == .allowed, book.isHolding {
      guard let unlock = book.unlock, unlock.isOpen else { return "open for no reason" }
      let most: TimeInterval = unlock.isForHelp ? 3600 : 300
      if unlock.locksAgain.timeIntervalSince(now) > most { return "open for over 5 minutes" }
      let locks = phone.timers.values.contains {
        $0.timer.name.hasPrefix("relock.\(unlock.name)") && wakes($0.timer, at: unlock.locksAgain)
      }
      if !locks, !(unlock.hasNoTimer && unlock.kind == .urgent), let last = on.map(\.unlock).max(),
        last > unlock.locksAgain
      {
        return "open with nothing to lock again"
      }
    }
    return nil
  }

  /// It begins then or ends then. One that knows only hours and minutes begins with the next minute.
  private func wakes(_ timer: LockTimer, at date: Date) -> Bool {
    if timer.starts(at: date, in: calendar) || timer.frees(date, in: calendar) { return true }
    guard case .daily = timer.hours else { return false }
    let minute = Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded(.up) * 60)
    return timer.starts(at: minute, in: calendar)
  }
}
