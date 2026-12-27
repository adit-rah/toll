import Foundation
import Promises
import Testing

@testable import TravelPages

@Suite struct BreakerNoLockTonightTests {
  @Test(arguments: [
    LockState.paused(.chosen, until: nil), .broken(.accessOff), .away,
  ])
  func noLockIsPromisedWhenNoneIsComingTonight(state: LockState) async {
    let traveller = await Traveller(start: tripStart)
    traveller.land(in: "Asia/Tokyo")
    traveller.at(tripStart.adding(1, in: traveller.calendar), 13)
    let span = traveller.lock.status(at: traveller.now).span
    let status = LockStatus(state, span: span, apps: 6, unlocksLeft: 3, version: 1)
    #expect(!drawnTitle(traveller.snapshot(lock: status)).hasPrefix("Apps now lock at"))
  }
}
