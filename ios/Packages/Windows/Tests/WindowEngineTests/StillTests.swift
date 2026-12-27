import Foundation
import Promises
import Testing

@testable import WindowEngine

@Suite struct StillTests {
  let span = Nights.facts(Nights.windows[0], Nights.toronto(23, 20, 30)).span

  @Test func aTapASecondLaterGetsTheSamePicture() {
    let now = Nights.toronto(23, 20, 30)
    #expect(Redraw.still(now.addingTimeInterval(0.4), span: span) == now)
    #expect(Redraw.still(now.addingTimeInterval(4.9), span: span) == now)
    #expect(Redraw.still(now.addingTimeInterval(5), span: span) == now.addingTimeInterval(5))
  }

  /// "Lock now" is at any second, and the window goes dark with it.
  @Test func aLockIsNeverDrawnLate() {
    let lock = Nights.toronto(23, 22, 13).addingTimeInterval(7.3)
    let early = Span(lock: lock, unlock: Nights.toronto(24, 7, 0))
    #expect(Redraw.still(lock, span: early) == lock)
    #expect(Redraw.still(lock.addingTimeInterval(1), span: early) == lock)
    #expect(Redraw.still(lock.addingTimeInterval(-0.1), span: early) < lock)
  }
}
