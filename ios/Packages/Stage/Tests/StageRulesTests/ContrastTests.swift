import Foundation
import Look
import Promises
import Testing
import WindowEngine

@testable import StageRules

/// A question's words sit on the window's own color, carried down under it. They have to read on it
/// whatever the hour.
@Suite struct ContrastTests {
  static let windows: [WindowID] = [.rooftops, .openSea, .plainSky]

  @Test(arguments: windows)
  func wordsReadOnTheCarriedGroundAtEveryHour(window: WindowID) {
    let now = moment(12)
    var worst = 21.0
    for half in 0..<48 {
      let time = now.now.addingTimeInterval(Double(half) * 30 * 60)
      for span in [now.lock.span, nil] {
        let facts = WindowFacts(window: window, now: time, span: span, sky: now.sky, moves: false)
        for size in [(390.0, 341.0), (390.0, 844.0), (375.0, 120.0)] {
          let tint = WindowEngine().draw(facts, Placement(width: size.0, height: size.1)).ground
          let byte = { (part: Double) in UInt32((min(1, max(0, part)) * 255).rounded()) }
          let ground = RGB(byte(tint.red) << 16 | byte(tint.green) << 8 | byte(tint.blue))
          for hour in Hour.named {
            let page = Palette(hour, land: ground)
            for behind in [page.ground, page.block.over(page.ground), page.bar] {
              worst = min(worst, page.text.contrast(on: behind))
              worst = min(worst, page.secondText.contrast(on: behind))
            }
          }
        }
      }
    }
    #expect(worst >= Contrast.words, "\(window.rawValue)")
  }
}
