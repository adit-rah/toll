import SwiftUI
import TollCore

/// Tonight's sky (D144, D145; design §2.3): a deep warm dusk, plum to ember, made from the app's
/// own warm colours (founder, 11 Dec: warm, not blue). Your sleep keeps its own night sky; the two
/// tabs share the stars, the dust and where the sky sits, not its colour. In Dark it holds a warm
/// colour no brighter than the blue it replaced, then gives way to the warm page; one small, faint
/// cloud of a deeper ember or plum drifts high on the right. Light has no sky: the page is the
/// page, since a wash over paper read as a stain (D167). Every value keeps Tonight's text at
/// design §2.3's ratios (D144, D145 have them).
public enum TonightSkyColor {
  /// A colour of the sky's gradient and how far down the screen it sits, as a share of the
  /// screen's height (Your sleep's sky is the top 45%).
  public struct Stop: Sendable {
    public let colour: Color
    public let at: CGFloat
  }

  /// A soft cloud of colour behind the stars: where its centre sits (shares of the sky's width and
  /// height), its strength at the centre, and its place in the drift's loop (`TonightNebula`).
  public struct Cloud: Sendable, Equatable {
    public let colour: Color
    public let x: CGFloat
    public let y: CGFloat
    public let opacity: Double
    public let phase: Double
  }

  public struct Palette: Sendable {
    public let stops: [Stop]
    public let clouds: [Cloud]
    public let horizonGlow: Color
  }

  /// The gradient holds its last stop to here, then gives way to the page by `TonightSkyLayer`'s
  /// share of the screen.
  public static let holdsTo: CGFloat = 0.45

  /// The background stars and Your sky's dust, in Dark, before their own opacity: a faint warm
  /// white, warmer than Your sky's starlight, so they sit in the warm dusk.
  public static let star = SkyColor.hex(0xF2E6D4)

  /// Inside the night's hours, when chosen (`TonightSky.black`, D166): true black, so the sky's
  /// pixels are off and only the stars are lit.
  public static let black = Palette(
    stops: [stop(0x000000, 0), stop(0x000000, 0.22), stop(0x000000, 0.45)],
    clouds: [],
    horizonGlow: .clear)

  /// The sky to draw: none in Light; black when `sky` says so, else the hour's. The night's hours,
  /// where black can be chosen, are always drawn dark (D166).
  public static func palette(_ sky: TonightSky, light: TonightSky.Light, dark: Bool) -> Palette? {
    dark && sky.black ? black : hour(light, dark: dark)
  }

  /// The hour's own colours, whatever the night's palette: the pause on the Lock Screen (D159).
  public static func hour(_ light: TonightSky.Light, dark: Bool) -> Palette? {
    dark ? night(light) : nil
  }

  /// Warm stops at the heights Your sleep's sky has its own (its sky is 45% of the screen): a
  /// near-black warm top, a deep middle and a held colour no brighter than the blue one it
  /// replaced. Evening leans ember, night plum, morning rose-brown; the day a dim warm grey-brown.
  /// Soft horizon scatter sits subtly beneath the hero without affecting text contrast.
  private static func night(_ light: TonightSky.Light) -> Palette {
    switch light {
    case .day:
      Palette(
        stops: [stop(0x1D1814, 0), stop(0x1A1512, 0.2), stop(0x171310, 0.385)],
        clouds: [cloud(0x3A2C20, 0.73, 0.16, 0.22, 0)],
        horizonGlow: SkyColor.hex(0x3A2C20).opacity(0.14))
    case .evening:
      Palette(
        stops: [stop(0x0B0606, 0), stop(0x1A0D10, 0.189), stop(0x2A1410, 0.333)],
        clouds: [cloud(0x7A321C, 0.73, 0.16, 0.24, 0)],
        horizonGlow: SkyColor.hex(0xD98548).opacity(0.16))
    case .night:
      Palette(
        stops: [stop(0x08060A, 0), stop(0x150C16, 0.225), stop(0x20121C, 0.45)],
        clouds: [cloud(0x5E284C, 0.73, 0.16, 0.26, 0)],
        horizonGlow: SkyColor.hex(0x5B2E4E).opacity(0.14))
    case .morning:
      Palette(
        stops: [stop(0x0A0707, 0), stop(0x181012, 0.203), stop(0x241614, 0.36)],
        clouds: [cloud(0x6E3828, 0.73, 0.16, 0.22, 0)],
        horizonGlow: SkyColor.hex(0xC98C72).opacity(0.16))
    }
  }

  private static func stop(_ hex: UInt32, _ at: CGFloat) -> Stop {
    Stop(colour: SkyColor.hex(hex), at: at)
  }

  private static func cloud(
    _ hex: UInt32, _ x: CGFloat, _ y: CGFloat, _ opacity: Double, _ phase: Double
  ) -> Cloud {
    Cloud(colour: SkyColor.hex(hex), x: x, y: y, opacity: opacity, phase: phase)
  }
}
