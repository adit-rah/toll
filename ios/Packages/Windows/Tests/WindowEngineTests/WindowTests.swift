import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

@Test func theDiceRollAsTheDesignsDid() {
  var dice = Dice(3)
  #expect(abs(dice.roll() - 0.237_964_627_091_891_37) < 1e-15)
  #expect(abs(dice.roll() - 0.544_229_225_295_951_9) < 1e-15)
  // Past the first 624 numbers, where the generator starts over.
  var other = Dice(29)
  for _ in 0..<1000 { _ = other.roll() }
  #expect(abs(other.roll() - 0.991_057_580_052_785_8) < 1e-15)
}

@Test(arguments: Nights.windows)
func everyWindowFileCanBeRead(window: WindowID) {
  let file = WindowSpec.file(window.rawValue)
  #expect(file.map(WindowSpec.faults) == [], "\(window.rawValue).json")
  let spec = WindowSpec.named(window)
  #expect(spec.id == window.rawValue)
  #expect(!spec.layers.isEmpty)
}

@Test func aMissingOrDamagedWindowIsPlainSky() {
  #expect(WindowSpec.named(WindowID(rawValue: "nowhere")).id == "plain")
  #expect(WindowSpec.read(Data("{ \"id\": \"x\"".utf8)) == nil)
}

private let cabin = """
  {"id": "cabin", "version": 1, "engine": 1, "edge": 0, "lightX": 0.8,
   "sky": {"eve": ["#000000","#000000","#000000","#000000"],
           "late": ["#000000","#000000","#000000","#000000"],
           "lock": ["#000000","#000000","#000000","#000000"],
           "day": ["#ffffff","#ffffff","#ffffff","#ffffff"],
           "dawn": ["#ffffff","#ffffff","#ffffff","#ffffff"]},
   "land": {"eve": ["#111111","#222222","#333333"], "late": ["#111111","#222222","#333333"],
            "lock": ["#111111","#222222","#333333"], "day": ["#111111","#222222","#333333"],
            "dawn": ["#111111","#222222","#333333"]},
   "layers": [
     {"kind": "ridge", "seed": 5, "base": -60, "amplitude": 30, "paint": ["far"], "hides": true,
      "mirror": 0.5},
     {"kind": "fall", "seed": 1, "count": 200, "speed": 248, "slant": 0.13, "size": 40},
     {"kind": "shape", "d": "M 0 0 -6 H 1 0 V b H 0 0 Z", "paint": ["near"], "hides": true}
   ]}
  """

/// A window is its file: one the engine has never heard of draws, and keeps the light's promise.
@Test func aNewWindowNeedsOnlyItsFile() throws {
  #expect(WindowSpec.faults(in: Data(cabin.utf8)) == [])
  let spec = try #require(WindowSpec.read(Data(cabin.utf8)))
  let place = Placement(width: 390, height: 844, horizon: 400)
  let engine = WindowEngine()
  let lock = Nights.usual.lock
  let before = engine.draw(spec, Nights.facts(.plainSky, lock.addingTimeInterval(-60)), place)
  #expect(lightShowing(before) > 0)
  #expect(before.living?.elements(at: 0).isEmpty == false)
  let last = engine.draw(spec, Nights.facts(.plainSky, lock.addingTimeInterval(-0.01)), place)
  #expect(lightShowing(last) == 0)
  let locked = engine.draw(spec, Nights.facts(.plainSky, lock), place)
  #expect(locked.living == nil)
}

@Test func aFriendsWindowAtNightIsDarkWhateverElseIsSaid() {
  for shape in WindowLook.Shape.allCases {
    let look = WindowLook(window: .rooftops, shape: shape, frame: .wood)
    func drawn(_ hour: FriendWindow.Hour, on: Bool) -> Picture {
      WindowEngine().friend(
        FriendWindow(look: look, hour: hour, lightIsOn: on), now: Nights.toronto(23, 20),
        sky: .toronto, width: 163, height: 184)
    }
    let night = drawn(.night, on: true)
    #expect(!night.elements(at: 0).contains { $0.role == .light })
    #expect(night.mask != nil)
    #expect(!drawn(.evening, on: false).elements(at: 0).contains { $0.role == .light })
    #expect(drawn(.evening, on: true).elements(at: 0).contains { $0.role == .light })
  }
}

/// Behind a page it's laid out like the person's own: no frame, the light where each window hangs it,
/// and dark ground at the bottom for the buttons. It still says only what the small one does.
@Test(arguments: Nights.windows)
func aFriendsWindowBehindAPageHasNoFrameAndDarkGround(window: WindowID) throws {
  let look = WindowLook(window: window, shape: .round, frame: .red)
  func drawn(_ hour: FriendWindow.Hour, on: Bool) -> Picture {
    WindowEngine().friend(
      FriendWindow(look: look, hour: hour, lightIsOn: on), now: Nights.toronto(23, 20),
      sky: .toronto, behind: Placement(width: 390, height: 844))
  }
  let evening = drawn(.evening, on: true)
  #expect(evening.mask == nil)
  #expect(!evening.elements(at: 0).contains { $0.role == .frame })
  let light = try #require(evening.below.first { $0.role == .light }?.outline.bounds)
  let across = WindowSpec.named(window).lightX
  #expect(abs(light.midX / 390 - across) < 0.01)
  #expect(evening.above.last { $0.role == .ground }?.outline.bounds.maxY == 844)
  #expect(!drawn(.evening, on: false).elements(at: 0).contains { $0.role == .light })
  #expect(!drawn(.night, on: true).elements(at: 0).contains { $0.role == .light })
}

@Test func snowLiesOnlyInASnowyWinter() {
  let engine = WindowEngine()
  #expect(engine.isSnowSeason(Nights.toronto(23, 20), .toronto))
  #expect(!engine.isSnowSeason(Nights.toronto(23, 20, month: 7), .toronto))
  #expect(!engine.isSnowSeason(Nights.toronto(23, 20), Nights.dry))
}

@Test func oneColorIsShapesInWhite() {
  for window in Nights.windows {
    let picture = WindowEngine().draw(
      Nights.facts(window, Nights.toronto(23, 20)),
      Placement(width: 338, height: 158, style: .oneColor))
    let all = picture.elements(at: 0)
    #expect(all.count > 1)
    #expect(all.allSatisfy { $0.paint == .solid(.white) })
  }
}

@Test(arguments: Nights.windows)
func everyWindowFileIsSound(window: WindowID) throws {
  let data = try #require(WindowSpec.file(window.rawValue))
  #expect(WindowSpec.faults(in: data) == [])
}
