import Foundation
import Promises
import StandIns
import WindowEngine

/// The nights the tests draw: the canvas's own, Wednesday December 23 2026 in Toronto.
enum Nights {
  static func toronto(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    return calendar.date(
      from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))
      ?? .distantPast
  }

  /// The canvas's Toronto, without the winter's snow, to set beside its pictures.
  static let dry = SkyPlace(
    city: "Toronto", latitude: 43.7, longitude: -79.4, timeZone: "America/Toronto",
    snowyWinters: false)

  static var usual: Span { Span(lock: toronto(23, 23, 10), unlock: toronto(24, 7)) }

  static func facts(
    _ window: WindowID, _ now: Date, span: Span? = usual, moves: Bool = true,
    sky: SkyPlace = dry
  ) -> WindowFacts {
    WindowFacts(window: window, now: now, span: span, sky: sky, moves: moves)
  }

  static let windows: [WindowID] = [
    .rooftops, .openSea, .plainSky, WindowID(rawValue: "lake"), WindowID(rawValue: "rain"),
    WindowID(rawValue: "train"), WindowID(rawValue: "snow"), WindowID(rawValue: "wing"),
    WindowID(rawValue: "orbit"),
  ]

  /// The words on the home screen, as the canvas sets them.
  static let eveningWords = [
    Box(x: 24, y: 92, width: 95, height: 20), Box(x: 24, y: 114, width: 200, height: 54),
    Box(x: 24, y: 172, width: 103, height: 18),
  ]
  /// The home screen on the usual phone and on the smallest: where its list begins, and its words.
  static let home = Placement(width: 393, height: 852, land: 539, home: true, words: eveningWords)
  static let smallHome = Placement(
    width: 375, height: 667, land: 378, home: true,
    words: [
      Box(x: 20, y: 56, width: 95, height: 20), Box(x: 20, y: 90, width: 200, height: 40),
      Box(x: 20, y: 144, width: 140, height: 20),
    ])
  static let lockedWords = [
    Box(x: 24, y: 92, width: 158, height: 20), Box(x: 24, y: 114, width: 196, height: 54),
    Box(x: 24, y: 172, width: 317, height: 18),
  ]
}
