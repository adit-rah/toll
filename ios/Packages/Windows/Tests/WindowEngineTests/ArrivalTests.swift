import Foundation
import Promises
import Testing

@testable import WindowEngine

@Suite struct ArrivalTests {
  @Test func lockingTakesTheLightDownThenItsAirThenBringsTheStars() {
    func at(_ t: Double) -> Arrival.Frame {
      Arrival.set.frame(at: t, fades: false, wordsTurn: false)
    }
    #expect(at(0) == .init(lightDown: 0, after: 0, stars: 0))
    // Down in 2 seconds, and what it warmed is still there.
    #expect(at(0.34) == .init(lightDown: 1, after: 0, stars: 0))
    #expect(at(0.6).after > 0 && at(0.6).stars == 0)
    #expect(at(1) == .init(lightDown: 1, after: 1, stars: 1))
    #expect(Arrival.set.seconds(fades: false) == 6)
  }

  @Test func theFirstLookInTheMorningBringsItUp() {
    func at(_ t: Double) -> Arrival.Frame {
      Arrival.rise.frame(at: t, fades: false, wordsTurn: true)
    }
    #expect(at(0).lightDown == 1 && at(0).after == 0)
    #expect(at(0.5).lightDown > 0 && at(0.5).lightDown < 1)
    #expect(at(1).lightDown == 0 && at(1).after == 1)
  }

  @Test(arguments: [Arrival.set, .rise])
  func withReduceMotionOnlyAFade(arrival: Arrival) {
    #expect(arrival.seconds(fades: true) < 1)
    for t in stride(from: 0.0, through: 1, by: 0.1) {
      let frame = arrival.frame(at: t, fades: true, wordsTurn: false)
      #expect(frame.lightDown == 0 && frame.after == t)
    }
  }

  @Test func theLightIsADepthOfItsOwn() {
    let picture = WindowEngine().draw(
      Nights.facts(.rooftops, Nights.toronto(23, 21)), Nights.home)
    let depths = Depths(picture.below)
    #expect(depths.light.map(\.role) == [.glow, .light])
    #expect(depths.drop(to: picture.allGone) > 0)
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
