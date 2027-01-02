import Foundation
import Promises
import Testing

@testable import WindowEngine

@Suite struct ArrivalTests {
  private static let tap = ContinuousClock.now

  private func after(_ seconds: Double) -> ContinuousClock.Instant {
    Self.tap.advanced(by: .seconds(seconds))
  }

  private func sets(_ at: Double) -> Arrival.Turn { .init(.set, began: after(at), seconds: 6) }
  private func rises(_ at: Double) -> Arrival.Turn { .init(.rise, began: after(at), seconds: 3.2) }

  private func at(
    _ seconds: Double, _ turns: [Arrival.Turn], inkTurns: Bool = false
  ) -> Arrival.Frame {
    Arrival.frame(of: turns, at: after(seconds), inkTurns: inkTurns)
  }

  @Test func lockingTakesTheLightDownThenItsAirThenBringsTheStars() {
    let locks = [sets(0)]
    #expect(at(-0.1, locks) == .evening && at(0, locks) == .evening)
    // Down in 2 seconds, and what it warmed is still there.
    #expect(at(2, locks).down == 1 && at(2, locks).night == 0 && at(2, locks).light == 1)
    #expect(at(3.6, locks).night > 0 && at(3.6, locks).stars == 0)
  }

  /// It ends as the locked page's own picture, and only then fades off it.
  @Test func itEndsAsTheNight() {
    let end = at(6, [sets(0)])
    #expect(end.down == 1 && end.night == 1 && end.stars == 1)
    #expect(end.light == 0 && end.shows == 1)
    let over = at(7, [sets(0)])
    #expect(over.night == 1 && over.shows == 0)
  }

  @Test func theFirstLookInTheMorningBringsItUp() {
    let up = [rises(0)]
    #expect(at(0, up, inkTurns: true).down == 1 && at(0, up, inkTurns: true).night == 1)
    #expect(at(1.6, up).down > 0 && at(1.6, up).down < 1)
    let end = at(3.2, up)
    #expect(end.down == 0 && end.night == 0 && end.stars == 0 && end.light == 1)
  }

  /// From wherever it is, the light comes back up and the night goes. Neither grows first, and nothing
  /// is a cut.
  @Test(arguments: [0.5, 1, 3, 4, 5.5, 8])
  func undoGoesBackFromWhereItIs(tapped: Double) {
    let undone = [sets(0), rises(tapped)]
    var last = at(tapped, [sets(0)])
    for step in 0...330 {
      let next = at(tapped + Double(step) / 100, undone)
      #expect(next.down <= last.down && next.night <= last.night && next.stars <= last.stars)
      #expect(last.down - next.down < 0.03 && last.night - next.night < 0.03)
      #expect(abs(next.light - last.light) < 0.03)
      last = next
    }
    #expect(last.down == 0 && last.night == 0 && last.stars == 0 && last.stays == 0)
  }

  @Test func lockingAgainGoesOnFromThere() {
    let locks = [sets(0), rises(3)]
    let twice = locks + [sets(4)]
    let (before, after) = (at(4, locks), at(4, twice))
    #expect(before.down > 0 && before.down < 1)
    #expect(after.down == before.down && after.night == before.night)
    #expect(at(4.5, twice).down > before.down && at(10, twice).night == 1)
  }

  /// The light came up with the moon still over it. Down, up, undone at any moment, locked again and
  /// undone again: there's one of them, or neither.
  @Test(arguments: [false, true])
  func theLightAndTheMoonAreNeverBothSeen(inkTurns: Bool) {
    var all = [[sets(0)], [rises(0)]]
    for first in stride(from: 0.1, through: 7, by: 0.3) {
      all.append([sets(0), rises(first)])
      for second in stride(from: 0.1, through: 3.4, by: 0.3) {
        all.append([sets(0), rises(first), sets(first + second)])
        all.append([sets(0), rises(first), sets(first + second), rises(first + second + 2.5)])
      }
    }
    for turns in all {
      for step in 0...280 {
        let frame = at(Double(step) / 20, turns, inkTurns: inkTurns)
        #expect(!(frame.showsLight && frame.stars > 0), "\(turns.count) at \(step)")
        #expect((0...1).contains(frame.stars) && (0...1).contains(frame.light))
      }
    }
  }

  /// The page it moves on took half a second to draw, and the night had gone by then.
  @Test func nothingMovesBeforeItBegins() {
    let waits = Arrival.Turn(.rise, began: nil, seconds: 3.2)
    #expect(at(2, [waits]) == at(0, [rises(0)]))
    #expect(at(2, [sets(0), waits]) == at(2, [sets(0)]))
  }

  /// Undone while it's still on its way down, it doesn't stand there first.
  @Test func undoneHalfWayItComesAtOnce() {
    let undone = [sets(0), rises(1)]
    #expect(at(1.1, undone).down < at(1, undone).down)
  }

  /// Asked for higher than the evening has it, it goes there as it comes up, and is behind the land
  /// wherever it began.
  @Test func whereTheLightIsBetweenTwoPlaces() {
    let picture = WindowEngine().draw(
      Nights.facts(.rooftops, Nights.toronto(23, 21)), Nights.home)
    let depths = Depths(picture.below)
    let gone = picture.allGone
    guard let sheet = depths.sheet else {
      Issue.record("no light")
      return
    }
    var higher = sheet
    higher.y -= 40
    func y(_ frame: Arrival.Frame) -> Double {
      depths.moved(frame, allGone: gone, page: higher).y + sheet.y
    }
    #expect(y(.evening) == sheet.y && abs(y(.night) - gone) < 0.001)
    #expect(abs(y(at(20, [sets(0), rises(1)])) - higher.y) < 0.001)
  }

  @Test func theLightIsADepthOfItsOwn() {
    let picture = WindowEngine().draw(
      Nights.facts(.rooftops, Nights.toronto(23, 21)), Nights.home)
    let depths = Depths(picture.below)
    #expect(depths.light.map(\.role) == [.glow, .light])
    #expect(depths.moved(.night, allGone: picture.allGone, page: nil).y > 0)
    #expect(!depths.far.isEmpty)
    let all = depths.sky + depths.stars + depths.moon + depths.light + depths.far
    #expect(all.count == picture.below.count)
  }

  @Test func aTiltIsFollowedSoftlyAndThenBecomesStill() {
    var tilt = Tilt()
    tilt.read(gravity: 0.2, after: 0)
    #expect(tilt.lean == 0)
    var before = 0.0
    var most = 0.0
    for _ in 0..<20 {
      tilt.read(gravity: 0.9, after: 0.03)
      // Never a jump, also where the phone was turned while no page looked.
      #expect(tilt.lean - before < 0.25)
      before = tilt.lean
      most = max(most, before)
    }
    #expect(most > 0.9 && most <= 1)
    for _ in 0..<600 { tilt.read(gravity: 0.9, after: 0.03) }
    #expect(abs(tilt.lean) < 0.03)
  }

  /// The nearer something is, the more it gives way, and never much.
  @Test func aTiltMovesEachDepthByHowNearItIs() {
    let clouds = WindowEngine().draw(
      Nights.facts(.rooftops, Nights.toronto(23, 16)), Nights.home
    ).clouds.sorted { $0.near < $1.near }.map(Tilt.cloud)
    #expect(clouds.count > 3 && clouds == clouds.sorted() && (clouds.first ?? 0) > 0)
    #expect((clouds.last ?? 9) < Tilt.far && Tilt.far < Tilt.near && Tilt.near <= 6)
  }

  /// The moon has gone before the night begins to, so it's never seen in a warm sky.
  @Test func theMoonGoesBeforeTheNight() {
    #expect(at(0.7, [rises(0)]).stars == 0 && at(0.4, [rises(0)]).night == 1)
  }

  /// Evening or night, a page's view stands on the same line, and the window can say which.
  @Test func theLandStandsWhereTheWindowSays() {
    let facts = Nights.facts(.rooftops, Nights.toronto(23, 21))
    var night = Nights.home
    night.night = true
    let stands = WindowEngine().horizon(facts.window, Nights.home)
    #expect(WindowEngine().draw(facts, Nights.home).horizon == stands)
    #expect(WindowEngine().draw(facts, night).horizon == stands && stands > 0)
  }
}
