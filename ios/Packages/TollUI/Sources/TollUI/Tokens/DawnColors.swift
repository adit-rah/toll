import SwiftUI

/// Dawn's colours (design §2.3, "Dawn", D123): a sunrise, the same in both appearances, since the
/// screen is the room's only light. Black at night so an OLED screen's pixels are off, then deep
/// red, amber and warm white as the light rises (`DawnLight.warmth`).
public enum DawnColor {
  /// The dark part: true black, not the page's near-black.
  public static let night = Color.black
  /// The rise's three stops, by warmth 0, 0.5 and 1: `#6E160A`, `#E88A2C`, `#FFEBCC`.
  public static let ember = light(0)
  public static let amber = light(0.5)
  public static let daylight = light(1)
  /// Words on the dark screen after a tap: a dim warm rose, 6.9:1 on black (D166), read without
  /// lighting the room.
  public static let dim = rgb(0xC0, 0x87, 0x70)
  /// Words in the morning's full light: 12:1 on `daylight`.
  public static let ink = rgb(0x3A, 0x24, 0x14)

  private static let stops: [(Double, Double, Double)] = [
    (0x6E, 0x16, 0x0A), (0xE8, 0x8A, 0x2C), (0xFF, 0xEB, 0xCC),
  ]

  /// The light's colour at a warmth from 0 (deep red) to 1 (warm white), between the stops.
  public static func light(_ warmth: Double) -> Color {
    let at = min(1, max(0, warmth)) * Double(stops.count - 1)
    let low = min(Int(at), stops.count - 2)
    let share = at - Double(low)
    let (a, b) = (stops[low], stops[low + 1])
    func mix(_ x: Double, _ y: Double) -> Double { (x + (y - x) * share) / 255 }
    return Color(red: mix(a.0, b.0), green: mix(a.1, b.1), blue: mix(a.2, b.2))
  }

  private static func rgb(_ red: Double, _ green: Double, _ blue: Double) -> Color {
    Color(red: red / 255, green: green / 255, blue: blue / 255)
  }
}
