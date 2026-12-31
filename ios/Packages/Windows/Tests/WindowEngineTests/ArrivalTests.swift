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
    _ seconds: Double, _ turns: [Arrival.Turn], fades: Bool = false, inkTurns: Bool = false
  ) -> Arrival.Frame {
    Arrival.frame(of: turns, at: after(seconds), fades: fades, inkTurns: inkTurns)
  }

  @Test func lockingTakesTheLightDownThenItsAirThenBringsTheStars() {
    let locks = [sets(0)]
    #expect(at(-0.1, locks) == .evening && at(0, locks) == .evening)
    // Down in 2 seconds, and what it warmed is still there.
    #expect(at(2, locks).down == 1 && at(2, locks).night == 0 && at(2, locks).glow == 1)
    #expect(at(3.6, locks).night > 0 && at(3.6, locks).stars == 0)
  }

  /// It ends as the locked page's own picture, and only then fades off it.
  @Test func itEndsAsTheNight() {
    let end = at(6, [sets(0)])
    #expect(end.down == 1 && end.night == 1 && end.stars == 1 && end.ground == 1)
    #expect(end.glow == 0 && end.shows == 1)
    let over = at(7, [sets(0)])
    #expect(over.night == 1 && over.shows == 0)
  }

  @Test func theFirstLookInTheMorningBringsItUp() {
    let up = [rises(0)]
    #expect(at(0, up, inkTurns: true).down == 1 && at(0, up, inkTurns: true).night == 1)
    #expect(at(1.6, up).down > 0 && at(1.6, up).down < 1)
    let end = at(3.2, up)
    #expect(end.down == 0 && end.night == 0 && end.stars == 0 && end.sheet == 1 && end.glow == 1)
  }

  /// From wherever it is, the light comes back up and the night goes. Neither grows first, and nothing
  /// is a cut.
  @Test(arguments: [0.5, 1, 3, 4, 5.5, 8], [false, true])
  func undoGoesBackFromWhereItIs(tapped: Double, fades: Bool) {
    let undone = [sets(0), rises(tapped)]
    var last = at(tapped, [sets(0)], fades: fades)
    for step in 0...330 {
      let next = at(tapped + Double(step) / 100, undone, fades: fades)
      #expect(next.down <= last.down && next.night <= last.night && next.stars <= last.stars)
      #expect(last.down - next.down < 0.03 && last.night - next.night < 0.03)
      #expect(abs(next.glow - last.glow) < 0.03 && abs(next.sheet - last.sheet) < 0.03)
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

  @Test(arguments: [Arrival.set, .rise])
  func withReduceMotionOnlyAFade(arrival: Arrival) {
    let turns = [Arrival.Turn(arrival, began: after(0), seconds: 6)]
    for tenth in 0...10 {
      let frame = at(Double(tenth) * 0.06, turns, fades: true)
      #expect(frame.down == 0 && frame.sheet == 1 - frame.night && frame.stars == frame.night)
    }
    #expect(at(0.6, turns, fades: true).night == (arrival == .set ? 1 : 0))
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
    let all = depths.sky + depths.stars + depths.light + depths.far
    #expect(all.count == picture.below.count)
  }

  @Test func aTiltSlidesTheFarLandThreePoints() {
    var tilt = Tilt()
    tilt.read(gravity: 0.2, after: 0)
    #expect(tilt.far == 0)
    tilt.read(gravity: 0.9, after: 0.03)
    #expect(tilt.far == 3)
    // Held that way, it becomes still.
    for _ in 0..<600 { tilt.read(gravity: 0.9, after: 0.03) }
    #expect(abs(tilt.far) < 0.01)
  }
}
