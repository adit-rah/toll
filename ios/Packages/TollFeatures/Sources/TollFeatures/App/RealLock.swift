import Foundation
import LockInApp
import Promises
import Start
import StartDevice

// The app's root is the one place that may load both the lock and the start, so they're joined here.

// Both are this app's own, and neither package may load the other.
// swift-format-ignore: AvoidRetroactiveConformances
extension LockHere: @retroactive StartingLock {
  public func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    let seed = LockSeed(start, nights: nights) { ChosenApps($0)?.count }
    await begin(with: LockStart(seed), at: now)
  }

  public func notes() -> LockNotes {
    let book = book
    return LockNotes(
      usual: book.usual, rules: book.rules, daytime: book.daytime, nights: book.nights,
      places: book.places)
  }
}

extension AppLock {
  static let here = AppLock(
    make: { LockHere.app(phone: $0) }, openAll: { LockHere.openAll() },
    wayOut: { BareWayOut().open(at: $0, in: $1).locksAgain })
}

extension LockStart {
  fileprivate init(_ seed: LockSeed) {
    self.init(
      usual: seed.usual, rules: seed.rules, apps: seed.apps, daytime: seed.daytime,
      daytimeApps: seed.daytimeApps, counted: seed.counted, nights: seed.nights,
      isPaused: seed.isPaused, pausedUntil: seed.pausedUntil)
  }
}
