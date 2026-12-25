import Foundation
import Promises

/// The timers the lock before this one asked for. They wake the same program, and any wake looks at
/// the clock, so they keep doing their work until this lock's own are running.
enum OldTimers {
  static func isOld(_ name: String) -> Bool {
    ["w", "s", "t", "door", "hold"].contains(name.prefix { $0 != "." })
  }

  /// The ones the lock that's on needs come first: the last is the first to give up its place.
  static func running(_ names: [String], for book: LockBook, at now: Date, in calendar: Calendar)
    -> [TimerBook.Running]
  {
    let known = names.sorted().compactMap { name in timer(name, for: book) }
    let on = [book.night?.span.unlock].compactMap { $0 } + book.daytimeOn.map(\.span.unlock)
    func isNeeded(_ timer: LockTimer) -> Bool {
      timer.name == "door" || on.contains { timer.frees($0, in: calendar) }
    }
    let order = ["w", "hold", "s", "door", "t"]
    return known.sorted { a, b in
      isNeeded(a) == isNeeded(b) ? rank(a, order) < rank(b, order) : isNeeded(a)
    }
    .map { TimerBook.Running(timer: $0, since: now) }
  }

  private static func rank(_ timer: LockTimer, _ order: [String]) -> Int {
    order.firstIndex { timer.name == $0 || timer.name.hasPrefix($0 + ".") } ?? order.count
  }

  /// "w.2230-0700" is a lock's hours, "s." the look after them, "t." the one just after noon. "door"
  /// ends an unlock, and "hold" a lock from another time zone.
  static func timer(_ name: String, for book: LockBook) -> LockTimer? {
    let parts = name.split(separator: ".")
    if parts.count == 2, ["w", "s", "t"].contains(parts[0]) {
      let times = parts[1].split(separator: "-").compactMap { Int($0) }
      guard times.count == 2 else { return nil }
      let from = TimeOfDay(times[0] / 100, times[0] % 100)
      let to = TimeOfDay(times[1] / 100, times[1] % 100)
      return LockTimer(name: name, hours: .daily(from: from, to: to))
    }
    if name == "hold", let end = book.lastUnlock {
      return LockTimer(
        name: name, hours: .once(Span(lock: end, unlock: end + LockNumbers.endCheck)))
    }
    if name == "door", let unlock = book.unlock {
      return LockTimer(
        name: name,
        hours: .once(Span(lock: unlock.opens, unlock: max(unlock.locksAgain, unlock.opens + 900))))
    }
    return nil
  }
}
