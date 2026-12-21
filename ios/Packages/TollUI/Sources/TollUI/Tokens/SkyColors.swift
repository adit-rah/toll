import SwiftUI
import TollCore

/// Your sky's colours (design §2.3, "Your sky"): a warm night, plum to ember, the same family as
/// Tonight's (D150). The sky is the same night in both appearances, so none of these follow light
/// or dark: only the land under it, drawn in `TollColor.bg`, does.
public enum SkyColor {
  /// A night's gradient, top to horizon, and the glow that rises from the horizon.
  public struct Palette: Sendable {
    public let stops: [Gradient.Stop]
    public let glow: Color
    /// How far the glow reaches up the sky, as a share of its height.
    public let glowReach: CGFloat
    /// Constellation names before a tap: as faint as this light allows while every placed name
    /// stays 4.5:1 or more on the sky behind it (D139). The morning's glow is the brightest, so
    /// its names are the sky's text.
    public let name: Color
  }

  /// The three lights (`SkyLight`): fixed, with nothing moving between them.
  public static func palette(_ light: SkyLight) -> Palette {
    switch light {
    case .evening:
      // Ember: Tonight's evening, carried down to a warm horizon.
      Palette(
        stops: [
          .init(color: hex(0x0B0606), location: 0), .init(color: hex(0x1A0D10), location: 0.42),
          .init(color: hex(0x2E1616), location: 0.74), .init(color: hex(0x46261F), location: 1),
        ],
        // The accent amber, low: the dusk the app is named for.
        glow: hex(0xE9B96E).opacity(0.42), glowReach: 0.7, name: hex(0xDCD3CA))
    case .night:
      // Plum, almost no glow.
      Palette(
        stops: [
          .init(color: hex(0x08060A), location: 0), .init(color: hex(0x150C16), location: 0.5),
          .init(color: hex(0x24132A), location: 1),
        ],
        glow: hex(0x4A2A44).opacity(0.35), glowReach: 0.35, name: hex(0xB0A79F))
    case .morning:
      // Rose-brown, with a pale peach first light.
      Palette(
        stops: [
          .init(color: hex(0x0A0707), location: 0), .init(color: hex(0x181012), location: 0.45),
          .init(color: hex(0x3A2422), location: 0.8), .init(color: hex(0x644840), location: 1),
        ],
        glow: hex(0xD9B8A4).opacity(0.45), glowReach: 0.5, name: hex(0xEEECE6))
    }
  }

  /// Lit stars, before their B–V tint: the dark `label`.
  public static let star = hex(0xEEECE6)
  /// Figure lines: a faint warm grey, so the sky reads as a sky. Marks, not words: names take
  /// their light's `name`.
  public static let line = hex(0x706760)
  /// Lines a tap brings forward (`SkyFocus`): one step up, a warm grey.
  public static let lineBright = hex(0xB0A79F)
  /// Names a tap brings forward: the sky's text, the brightest on every light.
  public static let nameBright = hex(0xEEECE6)
  /// The newest star and its glow: the dark accent.
  public static let newest = hex(0xE9B96E)
  /// The dust and the Milky Way: warm starlight at low opacity.
  public static let dust = hex(0xECE0D2)
  /// The moon's lit face, and its earthshine at low opacity.
  public static let moon = hex(0xF1EEE4)
  /// Text set on the sky: the dark `label`.
  public static let text = hex(0xEEECE6)

  /// A star's colour from its B–V index (`StarColour`), subtly.
  public static func star(bv: Double) -> Color {
    let tint = StarColour.tint(bv: bv)
    return Color(red: tint.red, green: tint.green, blue: tint.blue)
  }

  public static func hex(_ value: UInt32) -> Color {
    Color(
      red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
      blue: Double(value & 0xFF) / 255)
  }
}
