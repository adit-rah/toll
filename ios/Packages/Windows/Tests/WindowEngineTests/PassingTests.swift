import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

private let flown = Nights.windows.filter { !(WindowSpec.named($0).passing ?? []).isEmpty }

/// The one that's strongest at the hour its view has it.
private func passing(
  _ id: WindowID, seed: Int = 0, _ hour: Int = 14, _ minute: Int = 0
) -> Passing? {
  var facts = Nights.facts(id, Nights.toronto(23, hour, minute))
  facts.seed = seed
  return WindowEngine().draw(facts, Nights.home).passing.max { $0.strength < $1.strength }
}

private func hour(_ id: WindowID) -> Int { id.rawValue == "wing" ? 21 : 14 }

@Suite struct PassingTests {
  let start = Nights.toronto(23, 14).timeIntervalSince1970

  @Test(arguments: flown) func minutesPassBetweenTwo(id: WindowID) throws {
    let one = try #require(passing(id, hour(id)))
    var comes = one.comes(after: start)
    var gaps: [Double] = []
    for _ in 0..<40 {
      var gone = comes
      while one.isOut(at: gone) { gone += 0.5 }
      let next = one.comes(after: gone)
      gaps.append(next - gone)
      comes = next
    }
    // A plane far off takes longer to cross, and is as rare.
    #expect(gaps.allSatisfy { $0 > 30 && $0 < 400 })
    #expect(gaps.reduce(0, +) / 40 > 60 && Set(gaps.map { $0.rounded() }).count > 20)
  }

  @Test func notForEveryoneAtTheSameSecond() throws {
    let seconds = try (1...12).map {
      try #require(passing(.rooftops, seed: $0 * 977)).comes(after: start).rounded()
    }
    #expect(Set(seconds).count > 9)
  }

  /// In from one side and out at the other, with no jump on the way and never through the words.
  @Test(arguments: flown) func itCrossesWhole(id: WindowID) throws {
    let one = try #require(passing(id, hour(id)))
    let comes = one.comes(after: start)
    var boxes: [Box] = []
    var now = comes
    while one.isOut(at: now) {
      let drawn = one.elements(at: now).map(\.outline.bounds)
      let room = try #require(one.box(at: now))
      for box in drawn {
        #expect(box.x >= room.x && box.maxX <= room.maxX, "\(box) in \(room)")
        #expect(box.y >= room.y && box.maxY <= room.maxY, "\(box) in \(room)")
        #expect(box.y > 166)
      }
      if let first = drawn.first { boxes.append(first) }
      now += 1 / 30
    }
    let (first, last) = (try #require(boxes.first), try #require(boxes.last))
    #expect(first.maxX < 0 && last.x > 393 || first.x > 393 && last.maxX < 0)
    for (a, b) in zip(boxes, boxes.dropFirst()) { #expect(abs(a.midX - b.midX) < 9) }
  }

  /// Wings beat and rest: no two beats in a row are all there is, and it's never a picture that slides.
  @Test func aCrowBeatsItsWingsAndGlides() throws {
    let crow = try #require(passing(.rooftops))
    let comes = crow.comes(after: start)
    let spans = stride(from: 2.0, to: 14, by: 1.0 / 30).map { second -> Double in
      let boxes = crow.elements(at: comes + second).map(\.outline.bounds)
      return (boxes.map(\.maxY).max() ?? 0) - (boxes.map(\.y).min() ?? 0)
    }
    let steps = zip(spans, spans.dropFirst()).map { abs($0 - $1) }
    #expect(steps.filter { $0 > 0.5 }.count > 60)
    #expect(steps.filter { $0 < 0.05 }.count > 30)
  }

  @Test func birdsAreForTheDayAndTheEarlyEvening() {
    for id in flown where id.rawValue != "wing" {
      let late = WindowEngine().draw(Nights.facts(id, Nights.toronto(23, 22, 40)), Nights.home)
      #expect(!late.passing.contains { $0.kind != .plane })
    }
    // The plane's light only once it's dark.
    #expect(passing(.rooftops)?.kind == .crow)
    #expect(passing(.rooftops, 22, 40)?.kind == .plane)
  }
}
