import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

private let place = Placement(width: 390, height: 844, horizon: 270, words: Nights.eveningWords)

private func living(_ window: WindowID, _ now: Date, moves: Bool = true) -> Living? {
  WindowEngine().draw(Nights.facts(window, now, moves: moves), place).living
}

private func left(_ living: Living?, _ date: Date) -> Double {
  living?.elements(at: date.timeIntervalSince1970).map(\.outline.bounds.x).min() ?? -999
}

@Test func theShipCrossesSteadilyAndIsAtItsPlaceAtTheLock() {
  let ship = living(.openSea, Nights.toronto(23, 20))
  let lock = Nights.usual.lock
  let atRest = left(ship, lock)
  // 1.7 points a second, one way only.
  for second in stride(from: 100.0, to: 0, by: -1) {
    let now = left(ship, lock.addingTimeInterval(-second))
    #expect(abs(atRest - now - 1.7 * second) < 0.001)
  }
  #expect(abs(atRest + 11 - 0.795 * 390) < 0.001)
}

@Test func nothingMovesAfterTheLock() {
  let now = Nights.toronto(23, 23, 40)
  for window in Nights.windows {
    let locked = living(window, now)
    #expect(locked?.moves != true)
    let seconds = now.timeIntervalSince1970
    #expect(locked?.elements(at: seconds) == locked?.elements(at: seconds + 17))
  }
}

@Test func withReduceMotionItStandsStillAndIsStillThere() {
  for window in [WindowID.rooftops, .openSea] {
    let still = living(window, Nights.toronto(23, 20), moves: false)
    #expect(still?.moves == false)
    #expect(still?.elements(at: 0).isEmpty == false)
    #expect(still?.elements(at: 0) == still?.elements(at: 12345))
  }
}

@Test func theSmokeThinsAwayBeforeTheLock() {
  func strength(_ minute: Int) -> Double {
    let smoke = living(.rooftops, Nights.toronto(23, 23, minute))
    return smoke?.elements(at: 3).map(\.opacity).reduce(0, +) ?? 0
  }
  #expect(strength(0) > 1)
  #expect(strength(7) < strength(0))
  #expect(strength(10) == 0)
}

@Test func plainSkyHasNothingAlive() {
  #expect(living(.plainSky, Nights.toronto(23, 20)) == nil)
}

@Test func litWindowsOnlyGoOutAsTheLockNears() {
  var before = Int.max
  for minutes in stride(from: 100.0, through: 0.5, by: -0.5) {
    let facts = Nights.facts(.rooftops, Nights.usual.lock.addingTimeInterval(-minutes * 60))
    let lit = WindowEngine().draw(facts, place).below.filter { $0.role == .lamp }.count
    #expect(lit <= before)
    before = lit
  }
  #expect(before <= 1)
  // The house keeps its window.
  let locked = WindowEngine().draw(Nights.facts(.rooftops, Nights.usual.lock), place)
  #expect(!locked.below.contains { $0.role == .lamp })
  #expect(locked.elements(at: 0).contains { $0.role == .land && $0.opacity == 0.7 })
}

@Test func aSmallLockedWidgetKeepsOneWindowLit() {
  let picture = WindowEngine().draw(
    Nights.facts(.rooftops, Nights.toronto(23, 23, 40)),
    Placement(width: 338, height: 158, style: .widget))
  #expect(picture.below.filter { $0.role == .lamp }.count == 1)
}
