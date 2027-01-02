import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

/// Under a world seen from far above there's no cloud in the sky: its weather goes by below.
private let cloudy = Nights.windows.filter { $0.rawValue != "orbit" }

private func picture(
  _ id: WindowID, _ now: Date, moves: Bool = true, seed: Int = 0, on page: Placement = Nights.home
) -> Picture {
  var facts = Nights.facts(id, now, moves: moves)
  facts.seed = seed
  return WindowEngine().draw(facts, page)
}

@Suite struct CloudTests {
  let day = Nights.toronto(23, 14)

  @Test(arguments: cloudy, [0, 7, 1_798_068_123])
  func someAreAlwaysInSightByDayAndNeverMany(id: WindowID, seed: Int) {
    let clouds = picture(id, day, seed: seed).clouds
    for minute in 0..<240 {
      let seconds = day.timeIntervalSince1970 + Double(minute) * 30
      let seen = clouds.filter {
        $0.x(at: seconds) > -$0.box.width * 0.8 && $0.x(at: seconds) < 380
      }
      #expect((1...6).contains(seen.count), "\(seen.count) at \(minute)")
    }
  }

  /// In at one side, out at the other, steadily, and back to the beginning only out of sight.
  @Test(arguments: cloudy) func theyComeAndGoOutOfSight(id: WindowID) throws {
    let clouds = picture(id, day).clouds
    let wind = try #require(WindowSpec.named(id).clouds?.wind)
    for cloud in clouds {
      let start = day.timeIntervalSince1970
      var before = cloud.x(at: start)
      for tenth in 1..<4_000 {
        let now = cloud.x(at: start + Double(tenth) / 10)
        let step = now - before
        if abs(step) > 2 {
          #expect([now, before].allSatisfy { $0 <= -cloud.box.width || $0 >= 393 })
        } else {
          #expect(step * wind > 0)
        }
        before = now
      }
    }
  }

  /// One layer of cloud under one wind: the higher in the picture, the nearer, larger and faster.
  @Test(arguments: cloudy) func whatIsNearerIsFasterAndOneWindBlows(id: WindowID) throws {
    let spec = WindowSpec.named(id)
    let clouds = picture(id, day).clouds
    for (a, b) in zip(clouds, clouds.dropFirst()) where b.near > a.near {
      #expect(abs(b.crossing.speed) > abs(a.crossing.speed))
      #expect(b.box.maxY < a.box.maxY)
    }
    let wind = try #require(spec.clouds).wind
    // Rain and snow fall the way the wind goes.
    for layer in spec.layers where layer.kind == .fall { #expect((layer.slant ?? 0) * wind <= 0) }
    // So does the smoke.
    if spec.layers.contains(where: { $0.kind == .smoke }) {
      let smoke = try #require(picture(id, day).living).elements(at: 50).map(\.outline.bounds)
      let (low, high) = (smoke.max { $0.midY < $1.midY }, smoke.min { $0.midY < $1.midY })
      #expect(((high?.midX ?? 0) - (low?.midX ?? 0)) * wind > 0)
    }
    // What's farther off than the land that goes by is left behind more slowly.
    if id.rawValue == "train" {
      let slowest = spec.layers.compactMap(\.speed).map(abs).min() ?? 0
      #expect(clouds.allSatisfy { abs($0.crossing.speed) < slowest * 1.01 })
    }
  }

  @Test(arguments: cloudy) func theyAreOverTheLightAndBehindTheLand(id: WindowID) throws {
    let all = picture(id, day).elements(at: day.timeIntervalSince1970)
    let first = try #require(all.firstIndex { $0.role == .cloud })
    let last = try #require(all.lastIndex { $0.role == .cloud })
    // The light is under them, and shines through a little, so none cuts it in two.
    #expect(try #require(all.firstIndex { $0.role == .light }) < first)
    let through = try #require(all.last { $0.role == .light })
    #expect(through.opacity > 0.4 && through.opacity < 0.8)
    // All of the train's land goes by, so it's the living thing, which comes after.
    let land = all.firstIndex { $0.depth == .land } ?? all.count - 1
    #expect(land > last)
  }

  /// The same cloud stands in the same place behind the next page, over the same land.
  @Test(arguments: cloudy) func theyGoOnFromPageToPage(id: WindowID) {
    let next = Placement(
      width: 393, height: 852, land: 480, light: .standing(2),
      words: [Box(x: 24, y: 70, width: 200, height: 60)])
    let (here, there) = (picture(id, day, seed: 5), picture(id, day, seed: 5, on: next))
    #expect(here.clouds.count == there.clouds.count)
    for (a, b) in zip(here.clouds, there.clouds) {
      #expect(a.crossing == b.crossing && a.id == b.id)
      #expect(abs((here.horizon - a.box.y) - (there.horizon - b.box.y)) < 0.001)
    }
  }

  @Test func theLaterItIsTheLessMoves() {
    func strength(_ date: Date) -> Double {
      picture(.rooftops, date).clouds.reduce(0) { $0 + ($1.drawn.first?.opacity ?? 0) * $1.near }
    }
    #expect(strength(day) > strength(Nights.toronto(23, 21, 30)))
    #expect(strength(Nights.toronto(23, 21, 30)) > strength(Nights.toronto(23, 23, 5)))
  }

  @Test(arguments: Nights.windows) func nothingCrossesTheSkyAfterTheLock(id: WindowID) {
    for still in [picture(id, Nights.toronto(24, 1)), picture(id, day, moves: false, seed: 9)] {
      #expect(still.passing.isEmpty && still.clouds.allSatisfy { !$0.moves })
      let there = still.clouds.map { $0.x(at: 0) }
      #expect(there == still.clouds.map { $0.x(at: 99_999) })
      // And it's a good place, with one to see, whoever looks.
      if id.rawValue != "orbit" { #expect(there.contains { $0 > -40 && $0 < 300 }) }
    }
  }

  /// Wherever a cloud is, the words in front of it can be read as well as on a clear sky.
  @Test(arguments: cloudy) func wordsCanBeReadOnEveryCloud(id: WindowID) {
    for hour in 0..<24 {
      let now = Nights.usual.lock.addingTimeInterval(Double(hour - 12) * 3600 - 1500)
      let words = Nights.usual.contains(now) ? Nights.lockedWords : Nights.eveningWords
      let page = Placement(width: 393, height: 852, land: 539, home: true, words: words)
      let all = picture(id, now, on: page)
      let ink = Words.color(all.ink)
      // The sky is as light all the way across but for the glow, which is strongest at the right.
      let points = Words.points(words, over: all.horizon).enumerated().filter { $0.offset % 3 == 2 }
        .map(\.element)
      let sky = Words.behind(all.below.filter { $0.depth != .land && $0.role != .light }, points)
      for (point, clear) in zip(points, sky) {
        let least = min(4.5, ink.contrast(with: clear)) - 0.01
        for cloud in all.clouds where point.y > cloud.box.y && point.y < cloud.box.maxY {
          for share in [0.3, 0.45, 0.6, 0.8] {
            let x = point.x - cloud.box.width * share
            let behind = cloud.drawn.reduce(clear) { under, element in
              var element = element
              element.outline = element.outline.moved(x: x, y: 0)
              element.clip = nil
              return element.over(under, at: point)
            }
            #expect(ink.contrast(with: behind) >= least, "\(now) at \(point)")
          }
        }
      }
    }
  }
}

/// Each of these would have put something in the sky that its writer didn't mean.
@Test(arguments: [
  (#""clouds": {"seed": 1, "wind": 3, "by": [1, 1], "lanes": [[40, 90, 0]], "rest": 0}"#, "time"),
  (
    #""clouds": {"seed": 1, "wind": 3, "by": [1, 1, 1, 1, 1], "lanes": [[90, 90, 0], [40, 90, 0]], "rest": 0}"#,
    "from far"
  ),
  (
    #""clouds": {"seed": 1, "wind": 3, "by": [1, 1, 1, 1, 1], "lanes": [[40, 90]], "rest": 0}"#,
    "a lane"
  ),
  (#""passing": [{"kind": "crow", "up": 2, "by": [1, 1, 1, 1, 1]}]"#, "up"),
  (#""passing": [{"kind": "bat", "up": 90, "by": [1, 1, 1, 1, 1]}]"#, "can't be read"),
])
func aBadSkySaysWhatIsWrong(sky: String, fault: String) throws {
  let text = String(decoding: try #require(WindowSpec.file("sea")), as: UTF8.self)
  let start = try #require(text.range(of: "\"clouds\""))
  let end = try #require(text.range(of: "\"layers\"", range: start.upperBound..<text.endIndex))
  let bad = text.replacingCharacters(in: start.lowerBound..<end.lowerBound, with: sky + ", ")
  let faults = WindowSpec.faults(in: Data(bad.utf8))
  #expect(faults.contains { $0.contains(fault) }, "\(faults)")
}
