import Foundation
import Promises

extension Planner {
  /// New usual hours go to the lock here and nowhere else. A new time that has already gone by this
  /// evening would leave tonight with no lock at all, so tonight keeps the one it had.
  func move(to hours: UsualHours, at now: Date) async -> LockAnswer.Refusal? {
    let calendar = calendar()
    let before = lock.status(at: now)
    let old = lock.usual()
    if case .refused(let why, _) = await lock.send(.setUsual(hours), at: now) { return why }
    let night = Night(containing: now, in: calendar)
    guard before.state == .open, before.tonight == nil, let span = before.span, span.lock > now,
      Night(containing: span.lock, in: calendar) == night,
      let new = hours.byWeekday[night.weekday(in: calendar)],
      let from = night.date(at: new.lock, in: calendar), from <= now
    else { return nil }
    if case .refused(let why, _) = await lock.send(.tonight(span), at: now) {
      if let old { _ = await lock.send(.setUsual(old), at: now) }
      return why
    }
    return nil
  }
}
