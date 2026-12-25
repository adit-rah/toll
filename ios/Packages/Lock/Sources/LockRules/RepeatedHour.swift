import Foundation
import Promises

/// iPhone takes a timer as a time on the wall. When the clocks go back, some of those come twice in a
/// night, and nobody knows which one iPhone means.
extension TimeZone {
  func saysTwice(_ date: Date) -> Bool {
    // No zone changes twice in this long, and none goes back by more.
    let around: TimeInterval = 3 * 3600
    let back = Double(secondsFromGMT(for: date - around) - secondsFromGMT(for: date + around))
    return back > 0 && secondsFromGMT(for: date - back) > secondsFromGMT(for: date + back)
  }

  /// The first moment from there on, a quarter of an hour at a time, that the clock says once.
  func saidOnce(from date: Date, by step: TimeInterval) -> Date {
    var date = date
    while saysTwice(date) { date += step }
    return date
  }
}

extension Span {
  /// These hours, between two times that the clock says once. When the start isn't one, they start
  /// sooner, and `look` is how many minutes later the lock is woken for the moment that was asked for:
  /// iPhone counts that call back from the end, so it can't mean the other hour. They end as soon as
  /// they can, for the call that comes if that one is lost. When that has passed, they end as asked.
  func saidOnce(in zone: TimeZone, at now: Date) -> (hours: Span, look: Int?) {
    let step = LockNumbers.shortest
    guard zone.saysTwice(lock) else {
      return (Span(lock: lock, unlock: zone.saidOnce(from: unlock, by: step)), nil)
    }
    let from = zone.saidOnce(from: lock, by: -step)
    let soon = zone.saidOnce(from: lock + step, by: step)
    let end = soon > now ? soon : zone.saidOnce(from: max(unlock, soon), by: step)
    return (
      Span(lock: from, unlock: end),
      Int(lock.timeIntervalSince(from) / 60)
    )
  }
}
