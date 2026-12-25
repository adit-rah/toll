import Foundation
import Promises
import Testing

@testable import WindowEngine

private let engine = WindowEngine()

/// The most any part of the sky may change in a minute, out of 1 per color.
private let mostPerMinute = 0.05

/// A whole day around a lock, minute by minute, for a lock at every hour and half hour.
@Test(arguments: Nights.windows)
func theSkyNeverJumps(window: WindowID) {
  let spec = WindowSpec.named(window)
  var worst = (change: 0.0, at: "")
  for halfHour in 0..<48 {
    let lock = Nights.toronto(23, halfHour / 2, halfHour % 2 * 30)
    let span = Span(lock: lock, unlock: lock.addingTimeInterval(8 * 3600))
    var before: [Tint] = []
    for minute in (-12 * 60)...(12 * 60) {
      let now = lock.addingTimeInterval(Double(minute) * 60)
      let sky = Palette(spec, Moment(now: now, span: span, sky: Nights.dry)).sky
      for (a, b) in zip(before, sky) {
        let change = max(abs(a.red - b.red), abs(a.green - b.green), abs(a.blue - b.blue))
        if change > worst.change { worst = (change, "lock \(halfHour), minute \(minute)") }
      }
      before = sky
    }
  }
  #expect(worst.change < mostPerMinute, "\(worst)")
}

private let sizes: [Placement] =
  stride(from: 320.0, through: 440, by: 1).map {
    Placement(width: $0, height: 844, horizon: 424, words: Nights.lockedWords)
  } + [
    Placement(width: 158, height: 158, style: .widget),
    Placement(width: 155, height: 155, style: .widget),
    Placement(width: 338, height: 158, style: .widget),
    Placement(width: 329, height: 155, style: .widget),
    Placement(width: 170, height: 252, style: .widget, horizon: 166),
    Placement(width: 338, height: 354, style: .widget),
  ]

/// A slot is sky between two pieces of land, under 4 points across for at least 6 points down.
@Test(arguments: Nights.windows)
func noSlotOfSkyAtAnySize(window: WindowID) {
  var found: [String] = []
  for placement in sizes {
    let picture = engine.draw(Nights.facts(window, Nights.toronto(23, 20, 30)), placement)
    let land = picture.elements(at: 0)
      .filter { $0.role == .land && $0.stroke == nil && $0.opacity >= 1 && $0.clip == nil }
      .map { (element: $0, box: $0.outline.bounds) }
    guard let horizon = picture.below.first(where: { $0.role == .sky })?.outline.bounds.maxY else {
      continue
    }
    func sky(_ x: Double, _ y: Double) -> Bool {
      !land.contains {
        x >= $0.box.x && x <= $0.box.maxX && y >= $0.box.y && covers($0.element, Point(x, y))
      }
    }
    for y in stride(from: horizon - 100, to: horizon - 8, by: 7) {
      var run: Double?
      for x in stride(from: 0.25, to: placement.width, by: 0.5) {
        if sky(x, y) {
          run = run ?? x
        } else if let start = run {
          run = nil
          let middle = (start + x - 0.5) / 2
          if start > 0.25, x - start < 3.5, sky(middle, y + 6) {
            found.append("\(Int(placement.width))x\(Int(placement.height)) x \(middle) y \(y)")
          }
        }
      }
    }
  }
  #expect(found.isEmpty, "\(found.count), first \(found.prefix(5))")
}

@Test func aWidgetHasNoMovingLayerAndStillShowsTheThing() {
  for style in [Placement.Style.widget, .oneColor] {
    let place = Placement(width: 338, height: 354, style: style)
    for window in Nights.windows {
      #expect(engine.draw(Nights.facts(window, Nights.toronto(23, 20)), place).living == nil)
    }
  }
  // The ship is in the picture, at the place it comes to rest, whatever the minute.
  func ship(_ minute: Int) -> [Box] {
    engine.draw(
      Nights.facts(.openSea, Nights.toronto(23, 20, minute)),
      Placement(width: 338, height: 354, style: .widget)
    ).below.filter { $0.role == .living }.map(\.outline.bounds)
  }
  #expect(!ship(0).isEmpty && ship(0) == ship(7))
  #expect(ship(0).allSatisfy { abs($0.midX - 0.795 * 338) < 12 })
}

@Test func theMovingLayerIsNoBiggerThanWhatMoves() throws {
  let place = Placement(width: 390, height: 844, horizon: 270, words: Nights.eveningWords)
  for (window, most) in [(WindowID.rooftops, 0.03), (.openSea, 0.07)] {
    let picture = engine.draw(Nights.facts(window, Nights.toronto(23, 20)), place)
    let living = try #require(picture.living)
    let area = living.area
    #expect(area.width * area.height < most * 390 * 844)
    for second in stride(from: 0.0, to: 300, by: 0.7) {
      for element in living.elements(at: second) {
        let box = element.outline.bounds
        // What has sailed off the picture needs no drawing.
        if box.maxX < 0 || box.x > 390 { continue }
        #expect(box.y >= area.y - 0.01 && box.maxY <= area.maxY + 0.01)
        #expect(max(box.x, 0) >= area.x - 0.01 && min(box.maxX, 390) <= area.maxX + 0.01)
      }
    }
  }
}

/// Each of these would have drawn something other than what its writer meant.
@Test(arguments: [
  (#"{"kind": "shape", "d": "M 0 0 0 H 1"}"#, "read to its end"),
  (#"{"kind": "shape", "d": "M 0 0 0 H 1 0 V b"}"#, "ends with Z"),
  (#"{"kind": "roofline", "widths": [0, 0]}"#, "widths"),
  (#"{"kind": "roofline", "name": "a"}, {"kind": "windows", "on": "a", "size": 0}"#, "size"),
  (#"{"kind": "roofline", "name": "a"}, {"kind": "windows", "on": "a", "gaps": [0, 0]}"#, "gaps"),
  (#"{"kind": "windows", "on": "nothing"}"#, "earlier roofline"),
  (#"{"kind": "ridge", "amplitude": 30, "hide": true}"#, "no hide"),
  (#"{"kind": "ridge", "paint": ["mud"]}"#, "isn't a color"),
  (#"{"kind": "ridge", "when": ["winter"]}"#, "when"),
  (#"{"kind": "drift", "layers": []}"#, "needs layers"),
  (#"{"kind": "lake"}"#, "can't be read"),
  (#"{"kind": "fall"}, {"kind": "ridge"}, {"kind": "fall"}"#, "go together"),
  (#"{"kind": "globe", "paint": ["near"]}"#, "radius"),
  (#"{"kind": "dots", "d": "0 1 2"}"#, "4 at a time"),
  (#"{"kind": "drift", "arrive": [1], "layers": [{"kind": "ridge"}]}"#, "arrive"),
  (#"{"kind": "drift", "layers": [{"kind": "ridge", "hides": true}]}"#, "goes by"),
  (
    #"{"kind": "drift", "swing": {"about": "0 0 0", "every": 4, "keys": []}, "layers": []}"#, "keys"
  ),
])
func aBadFileSaysWhatIsWrong(layer: String, fault: String) {
  let times = ["eve", "late", "lock", "day", "dawn"]
  func table(_ count: Int) -> String {
    let colors = Array(repeating: "\"#000000\"", count: count).joined(separator: ",")
    return times.map { "\"\($0)\":[\(colors)]" }.joined(separator: ",")
  }
  let file = Data(
    """
    {"id":"x","version":1,"engine":1,"edge":0,"lightX":0.8,
     "sky":{\(table(4))},"land":{\(table(3))},"layers":[\(layer)]}
    """.utf8)
  let faults = WindowSpec.faults(in: file)
  #expect(faults.contains { $0.contains(fault) }, "\(faults)")
  #expect(WindowSpec.read(file) == nil)
}

/// Words over everything: the light has nowhere to go down, so it stays put and dims.
@Test func withNoRoomAtAllTheLightStandsStillAndDims() {
  let place = Placement(
    width: 375, height: 667, horizon: 200, words: [Box(x: 0, y: 20, width: 375, height: 300)])
  func light(_ hours: Double) -> Element? {
    let now = Nights.usual.lock.addingTimeInterval(-hours * 3600)
    return engine.draw(Nights.facts(.rooftops, now), place).below.first { $0.role == .light }
  }
  let (early, late) = (light(5), light(0.1))
  #expect(early != nil && early?.outline == late?.outline)
  #expect((late?.opacity ?? 1) < (early?.opacity ?? 0))
}
