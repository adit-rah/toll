import SwiftUI
import TollCore

/// Tonight's sky (D144, D145; design §2.3): the top of Your sky carried down into Tonight. In
/// Dark it is Your sky's palette for the hour at the same heights on the screen as on Your sleep,
/// held before Your sky's brighter horizon (where Tonight's words would lose contrast) and then
/// giving way to the page, with a nebula of the hour's colours. Unlike Your sky it follows the
/// appearance, since Tonight's words sit on it in the page's own colours: Light is a pale wash in
/// the hue of Your sky's light, with its glow, still. Every value keeps Tonight's text at design
/// §2.3's ratios (D144, D145 have them).
public enum TonightSkyColor {
  /// A colour of the sky's gradient and how far down the screen it sits, as a share of the
  /// screen's height (Your sleep's sky is the top 45%).
  public struct Stop: Sendable {
    public let colour: Color
    public let at: CGFloat
  }

  /// A soft cloud of colour behind the stars: where its centre sits (a share of the screen's width
  /// across and of its height down), its radius (a share of the width), its opacity at the centre,
  /// and its place in the drift's loop (`TonightNebula`).
  public struct Cloud: Sendable {
    public let colour: Color
    public let x: CGFloat
    public let y: CGFloat
    public let radius: CGFloat
    public let opacity: Double
    public let phase: Double
  }

  public struct Palette: Sendable {
    public let stops: [Stop]
    public let clouds: [Cloud]
  }

  /// The gradient holds its last stop to here, then gives way to the page by `TonightSkyLayer`'s
  /// share of the screen.
  public static let holdsTo: CGFloat = 0.45

  /// The background stars and Your sky's dust, in Dark, before their own opacity.
  public static let star = SkyColor.star

  public static func palette(_ light: TonightSky.Light, dark: Bool) -> Palette {
    dark ? night(light) : paper(light)
  }

  /// Your sky's stops at Your sleep's heights (its sky is 45% of the screen), the third darkened
  /// where Your sky's own would take `label2` under 6.5:1. Clouds: the hour's deeper colour high
  /// on each side, and its glow low, as Your sky's rises from the horizon.
  private static func night(_ light: TonightSky.Light) -> Palette {
    switch light {
    case .day:
      Palette(
        stops: [stop(0x172030, 0), stop(0x131A25, 0.385)],
        clouds: [
          cloud(0x2C3A5E, 0.8, 0.14, 0.55, 0.22, 0), cloud(0x22304A, 0.18, 0.4, 0.6, 0.22, 2.4),
        ])
    case .evening:
      Palette(
        stops: [stop(0x05070F, 0), stop(0x0C1030, 0.189), stop(0x1D1B44, 0.333)],
        clouds: [
          cloud(0x3A2B4E, 0.8, 0.14, 0.55, 0.55, 0), cloud(0x2A2350, 0.14, 0.22, 0.45, 0.4, 2.1),
          cloud(0xE9B96E, 0.3, 0.5, 0.6, 0.09, 4.2),
        ])
    case .night:
      Palette(
        stops: [stop(0x04060D, 0), stop(0x0A0E26, 0.225), stop(0x141A3B, 0.45)],
        clouds: [
          cloud(0x2A3366, 0.8, 0.14, 0.55, 0.45, 0), cloud(0x1E2A5A, 0.16, 0.4, 0.6, 0.4, 2.1),
          cloud(0x3A3F78, 0.6, 0.3, 0.35, 0.18, 4.2),
        ])
    case .morning:
      Palette(
        stops: [stop(0x070A18, 0), stop(0x131B3D, 0.203), stop(0x161E41, 0.36)],
        clouds: [
          cloud(0x4A5A7A, 0.8, 0.14, 0.55, 0.3, 0), cloud(0x2C3A5E, 0.16, 0.22, 0.45, 0.35, 2.1),
          cloud(0xB4C2D6, 0.3, 0.48, 0.6, 0.06, 4.2),
        ])
    }
  }

  /// A pale wash in the hue of Your sky's light, darkened only as far as `label2` keeps 7:1, and
  /// the hour's glow, low and still.
  private static func paper(_ light: TonightSky.Light) -> Palette {
    switch light {
    case .day:
      Palette(stops: [stop(0xCBD7E2, 0), stop(0xDDE2E5, 0.385)], clouds: [])
    case .evening:
      Palette(
        stops: [stop(0xD9D4DE, 0), stop(0xE3DEE0, 0.385)],
        clouds: [cloud(0xE9B96E, 0.5, 0.52, 0.8, 0.14, 0)])
    case .night:
      Palette(stops: [stop(0xD3D6DE, 0), stop(0xDFDFE1, 0.385)], clouds: [])
    case .morning:
      Palette(
        stops: [stop(0xD2DAE3, 0), stop(0xE2E3E3, 0.385)],
        clouds: [cloud(0xB4C2D6, 0.5, 0.52, 0.8, 0.3, 0)])
    }
  }

  private static func stop(_ hex: UInt32, _ at: CGFloat) -> Stop {
    Stop(colour: SkyColor.hex(hex), at: at)
  }

  private static func cloud(
    _ hex: UInt32, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ opacity: Double,
    _ phase: Double
  ) -> Cloud {
    Cloud(colour: SkyColor.hex(hex), x: x, y: y, radius: radius, opacity: opacity, phase: phase)
  }
}
