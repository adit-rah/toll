import Testing

@testable import StageRules

/// The phones pages are checked on, in points.
struct Phone: Sendable, CustomTestStringConvertible {
  let name: String
  let width: Double
  let height: Double
  let top: Double
  let bottom: Double

  static let se = Phone(name: "SE", width: 375, height: 667, top: 20, bottom: 0)
  /// The one everything is drawn on.
  static let drawn = Phone(name: "15", width: 393, height: 852, top: 59, bottom: 34)
  static let usual = Phone(name: "17", width: 402, height: 874, top: 62, bottom: 34)
  static let max = Phone(name: "17 Pro Max", width: 440, height: 956, top: 62, bottom: 34)
  static let all = [se, drawn, usual, max]

  var testDescription: String { name }
  func room(_ text: TextSize = .large) -> Room {
    Room(
      width: width, height: height - top - bottom, safeTop: top, safeBottom: bottom, text: text)
  }
}
