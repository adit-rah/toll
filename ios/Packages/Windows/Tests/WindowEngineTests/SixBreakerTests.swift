import Foundation
import Promises
import Testing

@testable import WindowEngine

/// Words the width of a medium widget, in the afternoon: a house in the rain stands up behind them.
@Test func noHouseStandsBehindWideWordsOnARainWidget() {
  let words = Box(x: 16, y: 16, width: 297, height: 46)
  let picture = WindowEngine().draw(
    Nights.facts(WindowID(rawValue: "rain"), Nights.toronto(23, 14)),
    Placement(width: 329, height: 155, style: .widget, words: [words]))
  let ink = Tint(picture.ink == .dark ? Tuning.wordsDark : Tuning.wordsLight)
  var worst = 21.0
  for i in 0...60 {
    for j in 0...8 {
      let p = Point(words.x + words.width * Double(i) / 60, words.y + words.height * Double(j) / 8)
      let behind = picture.elements(at: 0).filter { $0.stroke == nil }
        .reduce(Tint.black) { $1.over($0, at: p) }
      worst = min(worst, ink.contrast(with: behind))
    }
  }
  #expect(worst >= 4.5, "contrast \(worst) with \(picture.ink) words")
}
