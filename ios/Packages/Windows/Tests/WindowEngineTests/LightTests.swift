import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

/// Lock times of every kind: the usual one, half past two, the middle of the day, and the nights the
/// clocks change.
private let locks: [Date] = [
  Nights.toronto(23, 23, 10), Nights.toronto(24, 2, 30), Nights.toronto(23, 9),
  Nights.toronto(23, 14), Nights.toronto(8, 3, 30, month: 3), Nights.toronto(1, 1, 30, month: 11),
  Nights.toronto(21, 21, 45, month: 6),
]

private let places: [Placement] = [
  Placement(width: 390, height: 844, horizon: 270, words: Nights.eveningWords),
  Placement(width: 375, height: 667, horizon: 250, words: Nights.eveningWords),
  Placement(width: 320, height: 568),
  Placement(width: 430, height: 932),
  Placement(width: 338, height: 354, style: .widget),
  Placement(width: 338, height: 158, style: .widget),
  Placement(width: 158, height: 158, style: .widget),
  Placement(width: 170, height: 252, style: .widget, horizon: 166),
]

@Test(arguments: Nights.windows)
func theLightIsGoneAtExactlyTheLockTime(window: WindowID) {
  let engine = WindowEngine()
  for lock in locks {
    let span = Span(lock: lock, unlock: lock.addingTimeInterval(8 * 3600))
    for place in places {
      func picture(_ before: Double, moves: Bool = true) -> Picture {
        engine.draw(
          Nights.facts(window, lock.addingTimeInterval(-before), span: span, moves: moves), place)
      }
      let at = "\(window.rawValue) \(Int(place.width))x\(Int(place.height)) lock \(lock)"
      #expect(
        !picture(0).elements(at: 0).contains { $0.role == .light }, "drawn at the lock, \(at)")
      #expect(lightShowing(picture(0.01)) == 0, "still showing as it locks, \(at)")
      // And not gone before its time: a last sliver is there in the last minute. Land going by
      // may pass in front of it, so this looks with everything standing still.
      #expect(lightShowing(picture(60, moves: false)) > 0, "gone early, \(at)")
    }
  }
}

@Test(arguments: Nights.windows)
func theLightOnlySinks(window: WindowID) {
  var highest = 0.0
  for minutes in stride(from: 420.0, to: 0, by: -1) {
    let facts = Nights.facts(window, Nights.usual.lock.addingTimeInterval(-minutes * 60))
    let picture = WindowEngine().draw(facts, places[0])
    let y = picture.below.first { $0.role == .light }?.outline.bounds.y ?? 0
    #expect(y >= highest - 0.001)
    highest = y
  }
}

@Test func noLockToComeMeansNoLight() {
  let picture = WindowEngine().draw(
    Nights.facts(.rooftops, Nights.toronto(23, 20), span: nil), places[0])
  #expect(!picture.elements(at: 0).contains { $0.role == .light })
}

@Test func roofsStayUnderTheWords() {
  let words = [Box(x: 24, y: 68, width: 300, height: 180)]
  let picture = WindowEngine().draw(
    Nights.facts(.rooftops, Nights.toronto(23, 20)),
    Placement(width: 375, height: 667, horizon: 360, words: words))
  let land = picture.elements(at: 0).filter { $0.role == .land || $0.role == .lamp }
  for x in stride(from: 24.0, to: 324, by: 3) {
    #expect(!land.contains { covers($0, Point(x, 250)) }, "a roof behind the words at \(x)")
  }
}

@Test func anyWindowCanBeShownAtAnyHour() {
  let engine = WindowEngine()
  let now = Nights.facts(.rooftops, Nights.toronto(23, 14), span: nil)
  let evening = engine.facts(now, showing: .openSea, at: TimeOfDay(20, 30))
  #expect(evening.window == .openSea && evening.now == Nights.toronto(23, 20, 30))
  #expect(engine.draw(evening, places[0]).below.contains { $0.role == .light })
  let morning = engine.facts(now, showing: .openSea, at: TimeOfDay(8, 0))
  #expect(morning.now == Nights.toronto(24, 8) && engine.draw(morning, places[0]).ink == .dark)
}

@Test func theRedrawFallsOnTheLockItself() {
  var at = Nights.usual.lock.addingTimeInterval(-3725)
  var steps = 0
  while at < Nights.usual.lock, steps < 500 {
    at = Redraw.next(after: at, span: Nights.usual)
    steps += 1
  }
  #expect(at == Nights.usual.lock)
  #expect(Redraw.next(after: at, span: Nights.usual) == at.addingTimeInterval(600))
}

@Test(arguments: Nights.windows)
func aFingerDrawsTheLightAllTheWayDown(window: WindowID) {
  let engine = WindowEngine()
  let facts = Nights.facts(window, Nights.toronto(23, 20), moves: false)
  let place = places[0]
  func picture(_ pull: Double) -> Picture {
    var place = place
    place.pull = pull
    return engine.draw(facts, place)
  }
  func top(_ pull: Double) -> Double {
    picture(pull).below.first { $0.role == .light }?.outline.bounds.y ?? 0
  }
  let distance = engine.pullDistance(facts, place)
  #expect(distance > 40)
  // Every part of the way it has gone that part of the distance, so it stays under the finger.
  #expect(abs(top(0.5) - top(0) - distance / 2) < 0.001)
  #expect(lightShowing(picture(0)) > 0 && lightShowing(picture(1)) == 0)
  #expect(top(3) == top(1) && top(-1) == top(0))
}
