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
  Nights.home, Nights.smallHome,
  Placement(width: 440, height: 956, land: 600, home: true, words: Nights.eveningWords),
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

/// Minutes to the lock or since the unlock, against how much of it is behind the skyline and where
/// it stands across.
@Test(arguments: [
  (-600.0, -0.62, 1.0, 1.0), (-175, -0.62, 1, 1), (-80, 0.12, 1, 1), (-25, 0.55, 1, 1),
  (-0.001, 1, 1, 1), (0, 1, 1, 0), (200, 1, 1, 0), (470, 1, 0, 0), (478, 0.30, 0, 1),
  (500, -0.42, 0, 1), (640, -0.42, 0, 1),
])
func theOneRuleOfTheLight(minutes: Double, gone: Double, across: Double, air: Double) {
  let span = Nights.usual  // Eight hours less ten minutes.
  let rule = LightRule(now: span.lock.addingTimeInterval(minutes * 60), span: span)
  if minutes != -600 {
    #expect(abs(rule.gone - gone) < 0.001)
    #expect(abs(rule.across - across) < 0.001)
  } else {
    // By day it's on its way.
    #expect(rule.across > 0 && rule.across < 1 && rule.gone < -0.42 && rule.gone > -0.62)
  }
  #expect(abs(rule.air - air) < 0.001)
}

@Test func byDayTheLightCrossesOnceAndSlowly() {
  var (before, most) = (0.0, 0.0)
  for minute in 0..<960 {
    let now = Nights.usual.unlock.addingTimeInterval(Double(minute) * 60 - 86400)
    let across = LightRule(now: now, span: Nights.usual).across
    #expect(across >= before)
    most = max(most, across - before)
    before = across
  }
  #expect(before == 1 && most < 0.004, "\(before), \(most)")
}

@Test(arguments: Nights.windows)
func theLightOnlySinksInTheEvening(window: WindowID) throws {
  for place in [Nights.home, Nights.smallHome] {
    var highest = 0.0
    for minutes in stride(from: 175.0, to: 0, by: -1) {
      let facts = Nights.facts(window, Nights.usual.lock.addingTimeInterval(-minutes * 60))
      let y = try #require(lightBox(WindowEngine().draw(facts, place))).y
      #expect(y >= highest - 0.001)
      highest = y
    }
  }
}

@Test func noLockToComeMeansNoLight() {
  let picture = WindowEngine().draw(
    Nights.facts(.rooftops, Nights.toronto(23, 20), span: nil), places[0])
  #expect(!picture.elements(at: 0).contains { $0.role == .light })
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
