import Foundation
import Promises
import Testing

@testable import WindowEngine

@Suite struct ArrivalTests {
  @Test func lockingSinksTheLightThenBringsTheStars() {
    let start = Arrival.set.frame(at: 0)
    #expect(start.before == 1 && start.lightDown == 0 && start.stars == 0)
    let sunk = Arrival.set.frame(at: 0.5)
    #expect(sunk.lightDown == 1 && sunk.light == 0 && sunk.stars == 0)
    let end = Arrival.set.frame(at: 1)
    #expect(end.before == 0 && end.stars == 1)
    #expect(Arrival.set.seconds <= 1.2 && Arrival.rise.seconds <= 1.2)
  }

  @Test func daylightComesUpAndTheLightWithIt() {
    let start = Arrival.rise.frame(at: 0)
    #expect(start.sky == 0 && start.lightDown == 1 && start.light == 0)
    let end = Arrival.rise.frame(at: 1)
    #expect(end.sky == 1 && end.lightDown == 0 && end.light == 1 && end.land == 1)
  }

  @Test func theLightIsADepthOfItsOwn() {
    let facts = Nights.facts(.rooftops, Nights.toronto(23, 21))
    let picture = WindowEngine().draw(facts, Placement(width: 390, height: 844))
    let depths = Depths(picture.below)
    #expect(depths.light.map(\.role) == [.glow, .light])
    #expect(depths.drop(to: 600) > 0)
    let all = depths.sky.count + depths.stars.count + depths.light.count + depths.far.count
    #expect(all == picture.below.count)
  }

  @Test func aTiltSlidesTheLightSixPointsAndTheFarLandThree() {
    var tilt = Tilt()
    tilt.read(gravity: 0.2, after: 0)
    #expect(tilt.light == 0)
    tilt.read(gravity: 0.9, after: 0.03)
    #expect(tilt.light == 6 && tilt.far == 3)
    // Held that way, it becomes still.
    for _ in 0..<600 { tilt.read(gravity: 0.9, after: 0.03) }
    #expect(abs(tilt.light) < 0.01)
  }
}

@Suite struct ClearTopTests {
  /// The short picture over a question, on phones with a tall status bar and a short one.
  @Test(arguments: [(375.0, 230.0, 37.0), (390.0, 281.0, 79.0), (440.0, 320.0, 79.0)])
  func theLightKeepsClearOfTheStatusBar(width: Double, height: Double, clear: Double) {
    let facts = Nights.facts(.rooftops, Nights.toronto(23, 19))
    var placement = Placement(width: width, height: height)
    placement.clearTop = clear
    let light = WindowEngine().draw(facts, placement).below.first { $0.role == .light }
    #expect((light?.outline.bounds.y ?? 0) >= clear)
  }
}
