import Foundation
import Promises

extension LockRun {
  /// Asks iPhone for every timer the book wants and doesn't have yet.
  func startTimers(
    for book: inout LockBook, again: Bool, keeping before: LockBook, _ refused: inout Set<String>,
    _ there: Set<String>, at now: Date
  ) {
    let wanted = book.wantedTimers(at: now, in: calendar)
    let names = Set(wanted.map(\.name))
    book.adopt(wanted, there, at: now)
    var count = there.union(book.timers.running.map(\.timer.name)).count
    var spare = book.timers.running.map(\.timer.name).filter { name in
      // Apps are open now, and this is what shuts them again.
      !names.contains(name) && !(before.unlock.map { name.contains($0.name) } ?? false)
    }
    // Unknown to this version.
    spare += there.subtracting(names).subtracting(book.timers.running.map(\.timer.name)).sorted()
    // It locks again as well, until this unlock's own timer runs.
    spare.removeAll { LockBook.endOfWayOut($0) != nil }

    for timer in wanted where !refused.contains(timer.name) {
      let isRunning = book.timers.running.contains { $0.timer == timer }
      let isFresh = book.timers.running.contains { $0.timer.name == timer.name && $0.since == now }
      if isRunning, !again || isFresh { continue }
      if !isRunning, count >= LockNumbers.timers, let old = spare.popLast() {
        phone.stop([old])
        book.timers.running.removeAll { $0.timer.name == old }
        count -= 1
      }
      var taken: LockTimer? = timer
      if !phone.start(timer) {
        refused.insert(timer.name)
        if book.unlock?.hides(timer.name) != true { book.note(.timerRefused, at: now, timer.name) }
        taken = isRunning ? nil : anotherShape(of: timer, for: &book, &refused)
      }
      guard let taken else { continue }
      if !isRunning { count += 1 }
      book.timers.running.removeAll { $0.timer.name == taken.name }
      book.timers.running.append(.init(timer: taken, since: now))
    }
    book.timers.refused = refused.sorted()
  }
}
