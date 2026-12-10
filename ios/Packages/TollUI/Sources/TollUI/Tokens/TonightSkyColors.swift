import SwiftUI
import TollCore

/// Tonight's sky (D144; design §2.3). Unlike Your sky it follows the appearance, because Tonight's
/// words sit on it in the page's own colours: dark is Your sky's night (each light's two darkest
/// stops) with starlight; light is a pale wash of the same hour, with no stars. Every value keeps
/// Tonight's text at design §2.3's ratios (D144 has them), and the sky ends in the page's `bg`, so
/// cards and the strip sit on the page as before.
public enum TonightSkyColor {
  public struct Palette: Sendable {
    /// Under the status bar.
    public let top: Color
    /// Behind the state, where the sky starts to give way to the page.
    public let middle: Color
  }

  /// The background stars, in Dark, before their own opacity: Your sky's starlight.
  public static let star = SkyColor.star

  public static func palette(_ light: TonightSky.Light, dark: Bool) -> Palette {
    dark ? night(light) : paper(light)
  }

  private static func night(_ light: TonightSky.Light) -> Palette {
    switch light {
    case .day: Palette(top: hex(0x172030), middle: hex(0x131A25))
    case .evening: Palette(top: hex(0x05070F), middle: hex(0x0C1030))
    case .night: Palette(top: hex(0x04060D), middle: hex(0x0A0E26))
    case .morning: Palette(top: hex(0x070A18), middle: hex(0x131B3D))
    }
  }

  private static func paper(_ light: TonightSky.Light) -> Palette {
    switch light {
    case .day: Palette(top: hex(0xCBD7E2), middle: hex(0xDDE2E5))
    case .evening: Palette(top: hex(0xD9D4DE), middle: hex(0xE3DEE0))
    case .night: Palette(top: hex(0xD3D6DE), middle: hex(0xDFDFE1))
    case .morning: Palette(top: hex(0xD2DAE3), middle: hex(0xE2E3E3))
    }
  }

  private static func hex(_ value: UInt32) -> Color { SkyColor.hex(value) }
}
