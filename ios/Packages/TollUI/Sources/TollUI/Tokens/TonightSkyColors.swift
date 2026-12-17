import SwiftUI
import TollCore

/// Tonight's sky (D144, D145; design §2.3): a deep warm dusk, plum to ember, made from the app's
/// own warm colours (founder, 11 Dec: warm, not blue). Your sleep keeps its own night sky; the two
/// tabs share the stars, the dust and where the sky sits, not its colour. In Dark it holds a warm
/// colour no brighter than the blue it replaced, then gives way to the warm page; one small, faint
/// cloud of a deeper ember or plum drifts high on the right. Light is a still peach or amber
/// wash. It follows the appearance, since Tonight's words sit on it in the page's own colours, and
/// every value keeps Tonight's text at design §2.3's ratios (D144, D145 have them).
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
    /// Spike: a sky that runs to the screen's foot, its stops all its own, in place of holding
    /// its last stop and giving way to the page (`LightLook.sun`).
    public var reach: CGFloat? = nil
  }

  /// The gradient holds its last stop to here, then gives way to the page by `TonightSkyLayer`'s
  /// share of the screen.
  public static let holdsTo: CGFloat = 0.45

  /// The background stars and Your sky's dust, in Dark, before their own opacity: a faint warm
  /// white, warmer than Your sky's starlight, so they sit in the warm dusk.
  public static let star = SkyColor.hex(0xF2E6D4)

  public static func palette(_ light: TonightSky.Light, dark: Bool) -> Palette {
    dark ? night(light) : paper(light)
  }

  /// Inside the night's hours, when chosen (`TonightSky.black`, D166): true black, so the sky's
  /// pixels are off and only the stars are lit.
  public static let black = Palette(stops: [stop(0x000000, 0)], clouds: [])

  /// The sky to draw: black when `sky` says so, else the hour's in the appearance.
  public static func palette(_ sky: TonightSky, light: TonightSky.Light, dark: Bool) -> Palette {
    sky.black ? black : palette(light, dark: dark)
  }

  /// Warm stops at the heights Your sleep's sky has its own (its sky is 45% of the screen): a
  /// near-black warm top, a deep middle and a held colour no brighter than the blue one it
  /// replaced. Evening leans ember, night plum, morning rose-brown; the day a dim warm grey-brown.
  /// One small cloud of a deeper ember or plum high on the right, well above the state, about 5%
  /// brighter than the sky at its heart and fading out by about 7% of the sky (founder, 11 Dec).
  private static func night(_ light: TonightSky.Light) -> Palette {
    switch light {
    case .day:
      Palette(
        stops: [stop(0x1D1814, 0), stop(0x171310, 0.385)],
        clouds: [cloud(0x3A2C20, 0.74, 0.11, 0.26, 0.2, 0)])
    case .evening:
      Palette(
        stops: [stop(0x0B0606, 0), stop(0x1A0D10, 0.189), stop(0x2A1410, 0.333)],
        clouds: [cloud(0x5A2618, 0.74, 0.11, 0.26, 0.17, 0)])
    case .night:
      Palette(
        stops: [stop(0x08060A, 0), stop(0x150C16, 0.225), stop(0x20121C, 0.45)],
        clouds: [cloud(0x44203A, 0.74, 0.11, 0.26, 0.21, 0)])
    case .morning:
      Palette(
        stops: [stop(0x0A0707, 0), stop(0x181012, 0.203), stop(0x241614, 0.36)],
        clouds: [cloud(0x4E2A20, 0.74, 0.11, 0.26, 0.17, 0)])
    }
  }

  /// A pale peach or amber wash at every hour, darkened only as far as `label2` keeps 7:1, and the
  /// amber glow low and still at dusk and in the morning.
  private static func paper(_ light: TonightSky.Light) -> Palette {
    switch LightLook.current {
    case .today: break
    case .paper: return Palette(stops: [Stop(colour: TollColor.bg, at: 0)], clouds: [])
    case .hour: return hour(light)
    case .sun: return sun(light)
    }
    return switch light {
    case .day:
      Palette(stops: [stop(0xEEDFCF, 0), stop(0xEFE6DC, 0.385)], clouds: [])
    case .evening:
      Palette(
        stops: [stop(0xECD5C3, 0), stop(0xEEE0D4, 0.385)],
        clouds: [cloud(0xE9B96E, 0.5, 0.52, 0.8, 0.14, 0)])
    case .night:
      Palette(stops: [stop(0xE9D8D0, 0), stop(0xECE1DA, 0.385)], clouds: [])
    case .morning:
      Palette(
        stops: [stop(0xEFDCC8, 0), stop(0xEFE4D8, 0.385)],
        clouds: [cloud(0xE9B96E, 0.5, 0.52, 0.8, 0.1, 0)])
    }
  }

  /// Spike B: as light as the page at the top, near its hue, keyed to the hour and eased into the
  /// page by where the sky holds: daylight a touch clearer, the evening a trace of honey, the hour
  /// before the lock a touch dimmer, the morning pale gold. No glow, so nothing behind the words.
  private static func hour(_ light: TonightSky.Light) -> Palette {
    let top: (UInt32, UInt32, UInt32) =
      switch light {
      case .day: (0xEFEDE9, 0xEEECE7, 0xEDEBE5)
      case .evening: (0xF3E8D9, 0xF0E9DE, 0xEEEAE2)
      case .night: (0xEBE6DF, 0xECE8E1, 0xEDE9E3)
      case .morning: (0xF2ECE1, 0xF0EBE2, 0xEEEAE3)
      }
    return Palette(
      stops: [stop(top.0, 0), stop(top.1, 0.18), stop(top.2, 0.34), stop(0xEDEAE4, 0.45)],
      clouds: [])
  }

  /// Spike C: the page overhead, and in the evening, the hour before the lock and the morning a
  /// warm light rising from the screen's foot behind the strip, a little lighter than the page.
  private static func sun(_ light: TonightSky.Light) -> Palette {
    let low: (UInt32, UInt32, UInt32)
    switch light {
    case .day: return Palette(stops: [Stop(colour: TollColor.bg, at: 0)], clouds: [])
    case .evening: low = (0xF2EADF, 0xF8EBD8, 0xFDEBD2)
    case .night: low = (0xF0E9E1, 0xF4E8DD, 0xF6E8DA)
    case .morning: low = (0xF0EBE2, 0xF4EDDE, 0xF7EEDC)
    }
    return Palette(
      stops: [
        Stop(colour: TollColor.bg, at: 0), Stop(colour: TollColor.bg, at: 0.52),
        stop(low.0, 0.7), stop(low.1, 0.86), stop(low.2, 1),
      ], clouds: [], reach: 1)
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
