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
    // What's written down isn't what's true until there's room again, so only the phone is judged.
    if !phone.canWrite || !hasFile {
      let end = status.span?.unlock ?? .distantPast
      return isShut && now >= end ? "locked past its end" : nil
    }
    switch status.state {
    case .due: return "due, and it isn't locked"
    case .overdue: return "overdue, and it isn't open"
    default: break
    }
    if phone.shield == .shut, book.shield == .shut, phone.shut != book.shut {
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
    } else if phone.access == .allowed, book.shield != .leave,
      book.night?.isAway == false || book.daytimeOn.contains(where: { !$0.isAway })
    {
      guard let unlock = book.unlock, unlock.isOpen else { return "open for no reason" }
      if unlock.locksAgain.timeIntervalSince(now) > 300 { return "open for over 5 minutes" }
      let locks = phone.timers.values.contains {
        $0.timer.name.hasPrefix("relock.\(unlock.name)")
          && $0.timer.starts(at: unlock.locksAgain, in: calendar)
      }
      if !locks, !(unlock.hasNoTimer && unlock.kind == .urgent), let last = on.map(\.unlock).max(),
        last > unlock.locksAgain
      {
        return "open with nothing to lock again"
      }
    }
    return nil
  }
}
