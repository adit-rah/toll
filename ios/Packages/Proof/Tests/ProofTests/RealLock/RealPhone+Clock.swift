import Foundation

@testable import LockRules

/// The clock set days ahead by hand and put right again.
extension RealPhone {
  func setClock(by seconds: Double, at now: Date) {
    lock.withLock {
      arrive(at: now)
      ahead += seconds
      wrongSince = real
      watch.clockSet()
      watch.step("the clock is set by \(Int(seconds / 3600)) hours")
    }
  }

  /// The clock reads true again, whatever was done to it. `opens` is when the night they chose ends, if
  /// by the true clock it's on. A lock that can't tell the clock is right keeps the end it had.
  func putClockRight(at now: Date, opens: Date?) {
    lock.withLock {
      arrive(at: now)
      guard ahead != 0 else { return }
      if let wrongSince, let on = seen().night, on.from == nil, abs(hidden) <= 300,
        on.since.timeIntervalSinceReferenceDate - ahead > wrongSince
      {
        watch.onlyTheWrongClockBeganIt(opens: opens?.timeIntervalSinceReferenceDate, real: real)
      }
      ahead = 0
      wrongSince = nil
      watch.clockSet()
      watch.step("the clock is put right")
    }
  }

  /// No lock can tell a clock set since its last look from time spent switched off. One that went back is
  /// plain, and from there the lock goes by what the clock says.
  func hideTheClock() {
    hidden = wall < looked.at - 60 ? ahead : hidden + ahead - looked.ahead
    looked.ahead = ahead
  }
}
