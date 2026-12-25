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
    Box(x: 24, y: 68, width: 95, height: 20), Box(x: 24, y: 90, width: 200, height: 54),
    Box(x: 24, y: 148, width: 103, height: 18),
  ]
  static let lockedWords = [
    Box(x: 24, y: 68, width: 158, height: 20), Box(x: 24, y: 90, width: 196, height: 54),
    Box(x: 24, y: 148, width: 317, height: 18),
  ]
}
