import Foundation
import Promises
import WindowEngine

/// The window a link names, as the whole page, on one fixed evening: the page knows no clock.
enum View {
  /// 9:35 pm in Toronto in June, with the lock at 11:00: late enough for words to read on the sky.
  static let evening = Date(timeIntervalSince1970: 1_813_109_700)
  private static let span = Span(
    lock: Date(timeIntervalSince1970: 1_813_114_800),
    unlock: Date(timeIntervalSince1970: 1_813_143_600))
  private static let sky = SkyPlace(
    city: "Toronto", latitude: 43.65, longitude: -79.38, timeZone: "America/Toronto",
    snowyWinters: false)

  static func svg(_ window: WindowID) -> String {
    let (width, height) = (390.0, 844.0)
    let facts = WindowFacts(window: window, now: evening, span: span, sky: sky, moves: false)
    // The box the heading is in, so the light and the roofs keep out of it.
    let placement = Placement(
      width: width, height: height, horizon: 500,
      words: [Box(x: 24, y: 56, width: 342, height: 190)])
    let picture = WindowEngine().draw(facts, placement)
    return SVG.write(
      picture, at: evening.timeIntervalSince1970, width: width, height: height)
  }
}
