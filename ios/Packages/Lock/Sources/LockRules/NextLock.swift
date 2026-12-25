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
      let started = book.locksNow.filter { !on.contains($0) && !isWithoutTimer($0) }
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

  /// iPhone refused what would lock or unlock it at the last look, so nothing may promise it.
  private func isWithoutTimer(_ lock: Lock) -> Bool {
    let kinds = lock.id == nil ? ["night.", "tonight.", "check."] : ["day.", "daycheck."]
    let hours = daytime.first { $0.id == lock.id }.map {
      ["day.\($0.from.digits)-\($0.to.digits)", "daycheck.\($0.to.adding(1).digits)-"]
    }
    return timers.refused.contains { name in (hours ?? kinds).contains { name.hasPrefix($0) } }
  }

  private func nextMoment(after now: Date, in calendar: Calendar) -> Date? {
    var moments: [Date?] = [
      unlock?.opens, unlock?.locksAgain, pause?.from, pause?.until, night?.span.unlock,
      next(after: now, in: calendar)?.span.lock,
    ]
    moments += daytimeOn.map(\.span.unlock)
    moments += daytime.map { nextStart(of: $0, after: now, in: calendar) }
    return moments.compactMap { $0 }.filter { $0 > now }.min()
  }
}
