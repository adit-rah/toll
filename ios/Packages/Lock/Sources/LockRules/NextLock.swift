import Foundation
import Promises

extension LockBook {
  /// Goes through the moments ahead one by one, as the lock itself will, until something locks that
  /// isn't on now. Nil when nothing will within a week and a day.
  func nextLock(after now: Date, in calendar: Calendar) -> NextLock? {
    var book = self
    // Nobody knows where they'll be by then. Whatever a place keeps away now counts as on.
    book.seen = []
    book.settle(at: now, in: calendar, .app)
    let on = Set(book.locksNow)
    var at = now
    for _ in 0..<LockNumbers.momentsAhead {
      guard book.canLockAnything, let next = book.nextMoment(after: at, in: calendar),
        next < now + LockNumbers.ahead
      else { return nil }
      at = next
      book.settle(at: at, in: calendar, .app)
      if book.unlock?.isOpen == true { continue }
      let started = book.locksNow.filter {
        !on.contains($0) && !book.isMissed($0, at: at, in: calendar)
      }
      // The night's own first. Of two others, the one that ends later.
      guard
        let first = started.first(where: { $0.id == nil })
          ?? started.max(by: { $0.span.unlock < $1.span.unlock })
      else { continue }
      return NextLock(
        starts: at, ends: first.span.unlock, daytime: first.id,
        name: book.daytime.first { $0.id == first.id }?.name ?? "")
    }
    return nil
  }

  /// Whether anything can shut apps before `end`. Coming home can, and so can a timer that iPhone takes
  /// after all.
  func mayShut(before end: Date, from now: Date, in calendar: Calendar) -> Bool {
    var book = self
    book.seen = []
    book.unlock = nil
    book.timers.refused = []
    book.settle(at: now, in: calendar, .app)
    return book.isAnythingOn
      || book.nextLock(after: now, in: calendar).map { $0.starts < end } ?? false
  }

  private struct Lock: Hashable {
    var id: UUID?
    var span: Span
  }
  private var locksNow: [Lock] {
    (night.map { [Lock(id: nil, span: $0.span)] } ?? [])
      + daytimeOn.map { Lock(id: $0.id, span: $0.span) }
  }

  private var canLockAnything: Bool {
    canLock || !laterApps.isEmpty || daytime.contains { canLock($0.id) }
  }

  /// iPhone refused what would lock or unlock it at the last look, so nothing may promise it. A daytime
  /// lock comes all the same when other timers wake the lock then and at its end.
  private func isMissed(_ lock: Lock, at now: Date, in calendar: Calendar) -> Bool {
    func isRefused(_ kinds: [String]) -> Bool {
      timers.refused.contains { name in kinds.contains { name.hasPrefix($0) } }
    }
    guard let id = lock.id else { return isRefused(["night.", "tonight.", "check."]) }
    let own = daytime.first { $0.id == id }.map { ["day.\($0.from.digits)-\($0.to.digits)"] }
    guard isRefused(own ?? ["day."]) else { return false }
    let running = timers.running.map(\.timer)
    return !running.contains { $0.starts(at: now, in: calendar) || $0.frees(now, in: calendar) }
      || !running.contains { $0.frees(lock.span.unlock, in: calendar) }
  }

  private func nextMoment(after now: Date, in calendar: Calendar) -> Date? {
    var moments: [Date?] = [
      unlock?.opens, unlock?.locksAgain, pause?.from, pause?.until, night?.span.unlock,
      next(after: now, in: calendar)?.span.lock,
      // A skip is over when its lock would be, and hours that begin after that count again.
      tonight?.span.unlock,
    ]
    moments += daytimeOn.map(\.span.unlock)
    moments += daytime.map { nextStart(of: $0, after: now, in: calendar) }
    return moments.compactMap { $0 }.filter { $0 > now }.min()
  }
}
