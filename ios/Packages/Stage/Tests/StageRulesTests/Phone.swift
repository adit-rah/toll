import Look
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
  static let usual = Phone(name: "17", width: 402, height: 874, top: 62, bottom: 34)
  static let max = Phone(name: "17 Pro Max", width: 440, height: 956, top: 62, bottom: 34)
  static let all = [se, usual, max]

  var testDescription: String { name }
  /// Under the way out, down to the safe bottom.
  var room: Double {
    height - top - bottom - Metrics.Page.wayOut - Fit.bottomPadding(safeBottom: bottom)
  }
}
