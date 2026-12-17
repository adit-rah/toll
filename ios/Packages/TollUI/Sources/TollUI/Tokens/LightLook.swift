import CoreGraphics
import Foundation

/// Light-appearance directions for the founder to compare (spike only, not for merge). A Debug demo
/// named with a direction's suffix (`home-evening-as-paper`) draws Light that way; everything else,
/// and every Release build, draws today's. Dark and Night are the same in all of them.
public enum LightLook: String, Sendable, CaseIterable {
  case today
  /// A: calm paper. No wash at any hour; warm ink; the main button in Dark's honey amber.
  case paper
  /// B: the hour, barely. A wash as light as the page and near its hue, keyed to the hour; warm
  /// ink; the main button a deep copper.
  case hour
  /// C: a low sun. A's paper, with a warm light rising from the bottom edge, behind the strip, in
  /// the evening and the morning, as a real dusk is warm at the horizon, not overhead.
  case sun

  public static let current: LightLook = {
    #if DEBUG
      let name = UserDefaults.standard.string(forKey: "TollDemo") ?? ""
      for look in allCases where look != .today && name.hasSuffix(look.suffix) {
        return look
      }
    #endif
    return .today
  }()

  /// What a demo's name ends with to draw this direction. Not `-hour`: `home-night-hour` is a
  /// scenario.
  public var suffix: String { "-as-" + rawValue }

  /// The suffixes a demo's name may end with.
  public static var suffixes: [String] { allCases.dropFirst().map(\.suffix) }

  /// Today's light value, or the current direction's where it has one.
  static func pick(_ today: UInt32, _ values: [LightLook: UInt32]) -> UInt32 {
    values[current] ?? today
  }

  /// Today's light opacity, or the current direction's where it has one.
  static func alpha(_ today: CGFloat, _ values: [LightLook: CGFloat]) -> CGFloat {
    values[current] ?? today
  }
}
