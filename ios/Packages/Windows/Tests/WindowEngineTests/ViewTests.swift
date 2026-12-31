import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

private let engine = WindowEngine()

/// An hour of each kind: evening, near the lock, locked, just after the unlock, by day.
private let hours = [
  Nights.toronto(23, 20, 15), Nights.toronto(23, 22, 45), Nights.toronto(24, 0, 10),
  Nights.toronto(24, 7, 8), Nights.toronto(24, 13),
]

private let pages: [Placement] = [
  Nights.home, Nights.smallHome,
  Placement(width: 393, height: 852, land: 480, light: .standing(2)),
  Placement(width: 393, height: 852, land: 300, light: .none),
  Placement(width: 375, height: 667, land: 330, light: .standing(0.8)),
]

private func solidLand(_ elements: [Element]) -> [Element] {
  elements.filter { $0.role == .land && $0.stroke == nil && $0.opacity >= 1 }
}

/// Only light and colors change with the hour.
@Test(arguments: Nights.windows)
func theLandIsTheSameAtEveryHour(window: WindowID) {
  for place in pages {
    let drawn = hours.map { now in
      solidLand(engine.draw(Nights.facts(window, now, moves: false), place).below)
        .map(\.outline.bounds)
    }
    let outlines = drawn.map { boxes in
      stride(from: 4.0, to: place.width, by: 8).map { x in
        boxes.filter { $0.x <= x && $0.maxX >= x }.map(\.y).min() ?? 0
      }
    }
    for outline in outlines { #expect(outline == outlines[0], "\(place.land ?? 0)") }
  }
}

/// A file says how high its land stands where the light sets and rises, and the drawing agrees.
@Test(arguments: Nights.windows)
func theLineTheLightSetsBehindIsWhereTheFileSaysItIs(window: WindowID) throws {
  let spec = WindowSpec.named(window)
  let k = 393.0 / 390
  func line(_ now: Date) throws -> Double {
    let picture = engine.draw(Nights.facts(window, now, moves: false), Nights.home)
    let lamp = try #require(lightBox(picture))
    let all = picture.elements(at: 0)
    let at = try #require(all.firstIndex { $0.role == .light })
    let hiding = all[at...].filter { $0.role == .land && $0.stroke == nil && $0.opacity >= 1 }
    // Land that goes by has no one line, and the light is gone behind the lowest of it.
    return Skyline.lowest(hiding.map(\.outline), from: lamp.x, to: lamp.maxX) ?? picture.allGone
  }
  // A globe's edge falls away to the sides of the light.
  let near = spec.layers.contains { $0.kind == .globe } ? 12.0 : 6
  let evening = try line(Nights.toronto(23, 22, 45))
  #expect(abs(evening - (539 - spec.line * k)) < near, "\(evening)")
  let horizon = 539 - spec.line * k + spec.evening[1] * k
  let morning = try line(Nights.toronto(24, 7, 8))
  #expect(abs(morning - (horizon - spec.morning[1] * k)) < near, "\(morning)")
}

@Test(arguments: [(480.0, 336.0), (359, 215), (358, 292), (300, 234)])
func theSkylineFollowsFromWhereTheWordsBegin(land: Double, horizon: Double) {
  let place = Placement(width: 393, height: 852, land: land, light: .none)
  #expect(Stage(place, spec: .named(.openSea)).horizon == horizon)
}

/// The light goes behind the land, the air behind the light, and the ground over everything.
@Test(arguments: Nights.windows)
func theLayersAreInOrder(window: WindowID) throws {
  let picture = engine.draw(Nights.facts(window, Nights.toronto(23, 22)), Nights.home)
  let below = picture.below
  #expect(below.first?.role == .sky)
  let light = try #require(below.firstIndex { $0.role == .light })
  let air = try #require(below.firstIndex { $0.role == .glow })
  #expect(air < light)
  let far = below.indices.filter { below[$0].role == .land && below[$0].depth == .land }
  #expect(far.allSatisfy { $0 > light })
  #expect(!far.isEmpty || picture.living != nil)
  #expect(picture.above.last?.role == .ground)
  #expect(picture.above.contains { $0.role == .glow }, "no haze")
  let night = engine.draw(Nights.facts(window, Nights.toronto(23, 23, 40)), Nights.home).below
  #expect(!night.contains { $0.role == .light })
  let stars = night.indices.filter { night[$0].role == .star || night[$0].role == .moon }
  let land = night.firstIndex { $0.depth == .land } ?? night.count
  #expect(stars.allSatisfy { $0 < land })
}

/// No star, flake or drop, and no window, behind the words on any page.
@Test(arguments: Nights.windows)
func nothingSmallIsBehindTheWords(window: WindowID) {
  let small: Set<Role> = [.star, .lamp, .living, .moon]
  for place in [Nights.home, Nights.smallHome] {
    for now in hours {
      let picture = engine.draw(Nights.facts(window, now), place)
      for second in [0.0, 3.3, 17, 41] {
        for element in picture.elements(at: now.timeIntervalSince1970 + second)
        where small.contains(element.role) {
          let box = element.outline.bounds
          #expect(!place.words.contains { $0.meets(box) }, "\(element.role) at \(box), \(now)")
        }
      }
    }
  }
}

/// The page's words stand on this: second lines on it, on a block and on the bar of tabs, and the
/// chosen tab's bright name on its block.
@Test(arguments: Nights.windows)
func aPagesWordsReadOnTheGround(window: WindowID) {
  let bright = Tint(Tuning.wordsLight)
  for now in hours {
    let picture = engine.draw(Nights.facts(window, now), Nights.home)
    let most = picture.hours.max { $0.value < $1.value }?.key ?? .eve
    let quiet = Tint(Tuning.quietWords[most.rawValue] ?? "")
    let byDay = most == .day || most == .dawn
    let block = byDay ? Tuning.blockShareByDay : Tuning.blockShare
    let bar = picture.ground.mixed(bright, Tuning.barShare)
    #expect(quiet.contrast(with: picture.ground.mixed(bright, block)) >= 4.6, "\(now)")
    #expect(quiet.contrast(with: bar) >= 4.6, "\(now)")
    #expect(bright.contrast(with: bar.mixed(bright, block)) >= 4.6, "\(now)")
    #expect(abs(picture.hours.values.reduce(0, +) - 1) < 0.001)
  }
}

@Test(arguments: Nights.windows)
func aPageCanShowTheNightAtAnyHour(window: WindowID) {
  var place = Nights.home
  place.night = true
  let noon = engine.draw(Nights.facts(window, hours[4], moves: false), place)
  #expect(noon.hours == [.lock: 1] && noon.ink == .locked)
  #expect(!noon.below.contains { $0.role == .light })
  let locked = engine.draw(Nights.facts(window, hours[2], moves: false), Nights.home)
  #expect(noon.ground == locked.ground)
}

@Test func theLightStandsWhereAPageSaysWhateverTheHour() throws {
  let place = Placement(width: 393, height: 852, land: 480, light: .standing(2))
  let tops = try hours.filter { !Nights.usual.contains($0) }.map {
    try #require(lightBox(engine.draw(Nights.facts(.openSea, $0), place))).y
  }
  #expect(Set(tops).count == 1)
  let none = Placement(width: 393, height: 852, land: 480, light: .none)
  #expect(lightBox(engine.draw(Nights.facts(.openSea, hours[0]), none)) == nil)
}

@Test func aPageCanSayHowFarTheEveningHasGone() {
  var place = Placement(width: 393, height: 852, land: 480, light: .none)
  place.evening = 0
  let start = engine.draw(Nights.facts(.openSea, hours[4]), place)
  place.evening = 1
  let end = engine.draw(Nights.facts(.openSea, hours[4]), place)
  #expect(start.hours[.eve] == 1 && end.hours[.late] == 1)
}

/// Without the near house its window would hang in the dark, and the real sky is over a page of any size.
@Test func aSmallPhoneHasStarsAndNoWindowWithoutAHouse() {
  let night = hours[2]
  let roofs = engine.draw(Nights.facts(.rooftops, night), Nights.smallHome)
  #expect(!roofs.below.contains { $0.role == .lamp })
  let sea = engine.draw(Nights.facts(.openSea, night), Nights.smallHome)
  #expect(sea.below.count { $0.role == .star } >= 5)
}
