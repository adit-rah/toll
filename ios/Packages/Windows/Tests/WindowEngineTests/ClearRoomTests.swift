import Foundation
import Promises
import Testing

@testable import WindowEngine

/// The places words and buttons stand in the app's widgets and its cards: medium and large, with
/// one button, two, and the two stacked at the largest text.
private struct Room {
  let width: Double
  let height: Double
  let words: [Box]
  let buttons: [Box]
}

private let rooms: [Room] = [
  .init(
    width: 329, height: 155, words: [Box(x: 16, y: 16, width: 297, height: 46)], buttons: []),
  .init(
    width: 338, height: 158, words: [Box(x: 16, y: 16, width: 156, height: 54)],
    buttons: [Box(x: 16, y: 98, width: 150, height: 44)]),
  .init(
    width: 338, height: 354, words: [Box(x: 16, y: 16, width: 240, height: 86)],
    buttons: [
      Box(x: 16, y: 294, width: 147, height: 44), Box(x: 175, y: 294, width: 147, height: 44),
    ]),
  .init(
    width: 329, height: 345, words: [Box(x: 16, y: 16, width: 297, height: 150)],
    buttons: [
      Box(x: 16, y: 225, width: 297, height: 48), Box(x: 16, y: 281, width: 297, height: 48),
    ]),
]

/// Every window, through the evening, the night and the morning, in December snow and in June.
private var moments: [WindowFacts] {
  let snowy = SkyPlace(
    city: "Toronto", latitude: 43.65, longitude: -79.38, timeZone: "America/Toronto",
    snowyWinters: true)
  return (Nights.windows + [WindowID(rawValue: "stars")]).flatMap { id in
    [(12, 23), (6, 21)].flatMap { month, day in
      [14, 18, 21, 23, 3, 7].map { hour in
        Nights.facts(
          id, Nights.toronto(day, hour, month: month), sky: month == 12 ? snowy : Nights.dry)
      }
    }
  }
}

private let lit: Set<Role> = [.lamp, .star, .light]

/// Whether something later in the picture covers it at this point.
private func covered(_ elements: [Element], after index: Int, at p: Point) -> Bool {
  elements[(index + 1)...].contains { $0.stroke == nil && $0.role != .glow && $0.hides(p) }
}

extension Element {
  fileprivate func hides(_ p: Point) -> Bool {
    over(.black, at: p) != over(.white, at: p)
      ? over(.black, at: p).contrast(with: over(.white, at: p)) < 1.2 : true
  }
}

@Test func theLightEndsAboveTheShadeUnderTheButtons() throws {
  let room = rooms[1]
  var seen = 0
  for facts in moments {
    let picture = WindowEngine().draw(
      facts,
      Placement(
        width: room.width, height: room.height, style: .widget, words: room.words,
        buttons: room.buttons))
    let fade = try #require(ClearRoom.groundTop(room.buttons)) - Tuning.groundRise
    for element in picture.below + picture.above where element.role == .light {
      seen += 1
      let bounds = element.outline.bounds
      #expect(bounds.y + bounds.height <= fade, "\(facts.window.rawValue) \(facts.now)")
    }
  }
  #expect(seen > 0)
}

@Test func noLitThingStandsWhereWordsOrButtonsGo() {
  var wrong: [String] = []
  for facts in moments {
    for room in rooms {
      let picture = WindowEngine().draw(
        facts,
        Placement(
          width: room.width, height: room.height, style: .widget, words: room.words,
          buttons: room.buttons))
      for seconds in [0.0, 7, 31] {
        let elements = picture.elements(at: facts.now.timeIntervalSince1970 + seconds)
        for (i, element) in elements.enumerated()
        where lit.contains(element.role) || element.role == .living && element.isThing {
          let bounds = element.outline.bounds
          for box in room.words + room.buttons where box.meets(bounds) {
            let p = Point(
              (max(box.x, bounds.x) + min(box.maxX, bounds.maxX)) / 2,
              (max(box.y, bounds.y) + min(box.maxY, bounds.maxY)) / 2)
            if !covered(elements, after: i, at: p) {
              wrong.append("\(facts.window.rawValue) \(facts.now) \(element.role) \(room.width)")
            }
          }
        }
      }
    }
  }
  #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(8))")
}

@Test func wordsStayReadableOnEveryWindow() {
  var wrong: [String] = []
  for facts in moments {
    for room in rooms {
      let picture = WindowEngine().draw(
        facts,
        Placement(
          width: room.width, height: room.height, style: .widget, words: room.words,
          buttons: room.buttons))
      let ink: Tint =
        switch picture.ink {
        case .dark: Tint(Tuning.wordsDark)
        case .light: Tint(Tuning.wordsLight)
        case .locked: Tint(Tuning.wordsLight)
        }
      let drawn = picture.elements(at: facts.now.timeIntervalSince1970)
        .filter { $0.stroke == nil && $0.role != .living }
      var worst = 21.0
      for box in room.words {
        for i in 0...30 {
          for j in 0...6 {
            let p = Point(box.x + box.width * Double(i) / 30, box.y + box.height * Double(j) / 6)
            let behind = drawn.reduce(Tint.black) { $1.over($0, at: p) }
            worst = min(worst, ink.contrast(with: behind))
          }
        }
      }
      if worst < 4.5 {
        wrong.append(
          "\(facts.window.rawValue) \(facts.now) \(Int(room.height)) \(worst) \(picture.ink)")
      }
    }
  }
  #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(12))")
}

/// Rain is drawn as a few shapes, not one for every drop.
@Test func rainIsDrawnInAFewStrokes() {
  let facts = Nights.facts(WindowID(rawValue: "rain"), Nights.toronto(23, 20))
  let picture = WindowEngine().draw(facts, Placement(width: 390, height: 844))
  let drops = picture.living?.elements(at: facts.now.timeIntervalSince1970) ?? []
  let joined = Batches.joined(drops)
  #expect(drops.count > 150)
  #expect(joined.count < 40, "\(drops.count) became \(joined.count)")
}
