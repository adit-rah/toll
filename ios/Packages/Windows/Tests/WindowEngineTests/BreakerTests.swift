import Foundation
import Promises
import Testing

@testable import WindowEngine

private let engine = WindowEngine()

private func land(_ picture: Picture, _ p: Point) -> Bool {
  picture.elements(at: 0).contains { $0.role == .land && $0.stroke == nil && covers($0, p) }
}

@Test func everyPathInAWindowFileIsReadToItsEnd() {
  let text = PathText(width: 390, horizon: 424, bottom: 844, scale: 1)
  for window in Nights.windows {
    for layer in WindowSpec.named(window).layers {
      guard let d = layer.d else { continue }
      let commands = d.split(separator: " ").filter { "MLHVCQZ".contains($0) }.count
      #expect(text.steps(d).count == commands, "\(window.rawValue): \(d)")
    }
  }
}

/// The design has a low terrace to the right of the near house, its top 100 below the horizon.
@Test func theTerraceBesideTheNearHouseIsThere() {
  let picture = engine.draw(
    Nights.facts(.rooftops, Nights.toronto(23, 23, 40)),
    Placement(width: 390, height: 844, horizon: 424, words: Nights.lockedWords))
  // Before the ground's fade, which is see-through here, the only thing this low is the terrace.
  let behind = picture.below.filter { $0.role == .land }
  let terrace = behind.filter {
    covers($0, Point(300, 530)) && $0.outline.bounds.y > 500
  }
  #expect(!terrace.isEmpty)
}

/// 402 wide is the phone in the renders: sky shows between the plain roof and its neighbor.
@Test(arguments: [(20, 30), (23, 40), (8, 0)])
func noSliverOfSkyStandsBetweenTwoRoofs(hour: Int, minute: Int) {
  let picture = engine.draw(
    Nights.facts(.rooftops, Nights.toronto(23, hour, minute)),
    Placement(width: 402, height: 874, horizon: 424, words: Nights.lockedWords))
  #expect(land(picture, Point(275, 350)) && land(picture, Point(279, 350)), "not between roofs")
  #expect(land(picture, Point(277, 350)), "sky at 277, 350")
}

@Test(arguments: [(155.0, 93.0), (329, 297), (338, 306)])
func onAWidgetWithWordsTheLightIsStillThereAMinuteBefore(side: Double, words: Double) {
  let placement = Placement(
    width: side, height: side > 300 ? side < 330 ? 155 : 158 : side, style: .widget,
    words: [Box(x: 16, y: 16, width: words, height: 50)])
  let picture = engine.draw(
    Nights.facts(.rooftops, Nights.usual.lock.addingTimeInterval(-60)), placement)
  #expect(lightShowing(picture) > 0)
}

/// Large text on the smallest iPhone: words from 68 down to 300.
@Test(arguments: Nights.windows)
func withLargeTextTheLightStillShowsAndOnlySinks(window: WindowID) {
  let placement = Placement(
    width: 375, height: 667, words: [Box(x: 24, y: 68, width: 327, height: 232)])
  var tops: [Double] = []
  for hours in [6.0, 3, 1, 0.5] {
    let picture = engine.draw(
      Nights.facts(window, Nights.usual.lock.addingTimeInterval(-hours * 3600)), placement)
    tops.append(picture.below.first { $0.role == .light }?.outline.bounds.y ?? -1)
    #expect(lightShowing(picture) > 0, "hidden \(hours) h before the lock")
  }
  #expect(tops == tops.sorted(), "it rises: \(tops)")
}

@Test func noSnowFallsOntoTheRoofsInTheMiddleOfALock() {
  let snowy = SkyPlace(
    city: "Toronto", latitude: 43.7, longitude: -79.4, timeZone: "America/Toronto",
    snowyWinters: true)
  let span = Span(
    lock: Nights.toronto(30, 23, 10, month: 11), unlock: Nights.toronto(1, 7, month: 12))
  func roofs(_ now: Date) -> Int {
    engine.draw(
      Nights.facts(.rooftops, now, span: span, sky: snowy), Placement(width: 390, height: 844)
    ).below.filter { $0.role == .land }.count
  }
  #expect(roofs(Nights.toronto(30, 23, 59, month: 11)) == roofs(Nights.toronto(1, 0, 1, month: 12)))
}

/// Someone who locks at 9 am: eight hours before, the night sky turns back into sunset.
@Test func theSkyDoesNotJumpAtOneInTheMorningForADaySleeper() {
  let span = Span(lock: Nights.toronto(24, 9), unlock: Nights.toronto(24, 16))
  func horizon(_ now: Date) -> Tint {
    Palette(.named(.plainSky), Moment(now: now, span: span, sky: Nights.dry)).sky[3]
  }
  let (a, b) = (horizon(Nights.toronto(24, 0, 59)), horizon(Nights.toronto(24, 1, 1)))
  #expect(abs(a.red - b.red) < 0.05, "\(a.red) then \(b.red)")
}

/// Read, these two would draw forever (roofs no wider than nothing) or cut a shape off in silence.
@Test(arguments: [
  #"{"kind": "roofline", "widths": [0, 0]}"#,
  #"{"kind": "shape", "d": "M 0 0 0 H 1 0 V b Z H 1 .3 0 0"}"#,
])
func aDamagedLayerMakesTheFileUnreadable(layer: String) {
  let colors = ##"["#000000","#000000","#000000","#000000"]"##
  let sky = ["eve", "late", "lock", "day", "dawn"].map { "\"\($0)\":\(colors)" }
  let land = ["eve", "late", "lock", "day", "dawn"].map {
    "\"\($0)\":[\"#000000\",\"#000000\",\"#000000\"]"
  }
  let file = """
    {"id":"x","version":1,"engine":1,"edge":0,"lightX":0.8,
     "sky":{\(sky.joined(separator: ","))},"land":{\(land.joined(separator: ","))},
     "layers":[\(layer)]}
    """
  #expect(WindowSpec.read(Data(file.utf8)) == nil)
}
