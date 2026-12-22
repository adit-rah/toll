import SwiftUI
import UIKit

/// Dusk's palette: the design canvas's tokens (sticky note s4), dark first (decisions D36), with no
/// large bright area in either appearance (design §2.3). Light mode is warm paper: page and cards
/// near 80% luminance, cards a step darker than the page and edged with a hairline, never white,
/// with warm ink and honey fills (D167). Text stays strong in both. Inside the night's hours every token takes its Night value instead
/// (`NightTrait`, D166): true black, warm amber words, and nothing filled brighter than 3% of white,
/// so the screen lights the room as little as it can. Every colour on screen comes from here;
/// Increase Contrast goes further.
public enum TollColor {
  public static let bg = dynamic(light: 0xEDEAE4, dark: 0x131210, night: 0x000000)
  /// Cards and rows. Never brighter than the page (`tollSurface` adds the hairline).
  public static let surface = dynamic(light: 0xE6E3DC, dark: 0x1C1A17, night: 0x100E0B)
  /// Sheets and popovers: `surface` by day; one step up at night, so a sheet stands off the black.
  public static let sheet = dynamic(light: 0xE6E3DC, dark: 0x1C1A17, night: 0x191612)
  /// Icon tiles, progress tracks, the Apple tile, disabled buttons.
  public static let surfaceRaised = dynamic(light: 0xDAD6CE, dark: 0x25231F, night: 0x221D17)
  /// Hairlines between rows, and around cards.
  public static let separator = dynamic(light: 0xCFCAC0, dark: 0x2D2B27, night: 0x5F5341)
  /// The chosen segment of Apple's segmented control: one step up from its track, and no brighter
  /// than the page.
  public static let chosen = dynamic(light: 0xEDEAE4, dark: 0x45423D, night: 0x362E25)
  /// Chart bars that are not tonight, the sheet grabber, dashed empty slots.
  public static let bar = dynamic(light: 0xC6C1B6, dark: 0x35332E, night: 0x2C2620)

  /// Body text: 11:1 or more on every surface and tint; Night's 11:1 or more. Light's is a warm
  /// ink, the paper's own hue (D167).
  public static let label = dynamic(
    light: 0x1E1B17, dark: 0xEEECE6, night: 0xE8CCA5, lightContrast: 0x0F0D0B,
    darkContrast: 0xF7F5F0, nightContrast: 0xF9E0BB)
  /// Secondary text, often small: 7.4:1 or more on the page, cards and tiles in light, 8.9:1 in
  /// dark (D139, D166, D167), 8.2:1 at night.
  public static let label2 = dynamic(
    light: 0x433D36, dark: 0xCAC2B6, night: 0xCCB290, lightContrast: 0x332E28,
    darkContrast: 0xE2DBD1, nightContrast: 0xDEC8A6)
  /// Marks, not text: chevrons, empty pips, outlines, dashed slots. At least 3:1, so never used
  /// for words someone needs to read.
  public static let label3 = dynamic(
    light: 0x787167, dark: 0x77736B, night: 0xAD977A, lightContrast: 0x615B53,
    darkContrast: 0x8E8A83, nightContrast: 0xC2AE91)
  /// Tonight's big time: `label` by day, Night's second text at night, so the largest words on the
  /// screen are not its brightest.
  public static let hero = dynamic(
    light: 0x1E1B17, dark: 0xEEECE6, night: 0xCCB290, lightContrast: 0x0F0D0B,
    darkContrast: 0xF7F5F0, nightContrast: 0xDEC8A6)
  /// A number going the right way (fewer stops): 5.4:1 or more in light, tiles included (D139).
  public static let ok = dynamic(
    light: 0x1F5C42, dark: 0x86C9A9, night: 0x79C6B5, lightContrast: 0x174A35,
    darkContrast: 0xA3D9BF)
  /// Over a limit, and deleting: a red that stays apart from the amber for deutan and protan
  /// vision too (D166). Always with its glyph and words.
  public static let warn = dynamic(
    light: 0xA3241C, dark: 0xEE9E74, night: 0xFD8168, lightContrast: 0x861A14,
    darkContrast: 0xF4B693)

  /// Amber ink: links, glyphs, what is on, and the small filled marks that carry meaning (dots,
  /// pips, capacity bars, setup's progress, the home pin), which need 3:1 on the page. Light mode
  /// darkens it so text on a tint stays above 4.5:1; increased contrast goes further.
  public static let accent = dynamic(
    light: 0x744C0B, dark: 0xE9B96E, night: 0xEBA14B, lightContrast: 0x5E3D09,
    darkContrast: 0xF2CD91)
  /// The amber at 14% behind a leading icon or "On now"; in light the honey fill at 22%, since the
  /// deep ink at 14% came out khaki on the paper (D167).
  public static let accentSoft = tint(
    light: 0xE2A854, dark: 0xE9B96E, night: 0xEBA14B, lightAlpha: 0.22, alpha: 0.14)
  /// The warn colour at 12% behind "Delete block".
  public static let warnSoft = tint(light: 0xA3241C, dark: 0xEE9E74, night: 0xFD8168, alpha: 0.12)
  /// Text and glyphs on small amber ink (a dot, a pip): warm paper rather than white.
  public static let onAccent = dynamic(light: 0xF6F4EF, dark: 0x1C1408)
  /// A filled amber area: the main button, the night's bar on the strip, a chosen chip, a switch
  /// that is on. The amber itself by day, in light a honey a step deeper than Dark's, so the main
  /// button is not the screen's darkest mass (D167); at night a dark amber panel, since a lit
  /// amber area would light the room. Its edge against the light page is 1.8:1: its words carry
  /// it, as on Night's panel.
  public static let accentFill = dynamic(
    light: 0xE2A854, dark: 0xE9B96E, night: 0x3A2A16, darkContrast: 0xF2CD91)
  /// Words and glyphs on `accentFill`: dark on the honey (8.6:1 in light), 8.1:1 on the night's
  /// panel.
  public static let onAccentFill = dynamic(light: 0x1C1408, dark: 0x1C1408, night: 0xEEBF7C)
  /// The edge of a chosen chip: amber ink in light, where the honey alone is 1.5:1 against an
  /// unchosen chip, so the choice doesn't rest on hue (D167). The fill's own colour in dark and at
  /// night, where the fill already stands apart, so it draws nothing new there.
  public static let accentFillEdge = dynamic(
    light: 0x744C0B, dark: 0xE9B96E, night: 0x3A2A16, lightContrast: 0x5E3D09,
    darkContrast: 0xF2CD91)
  /// A filled grey area that means "on": another block's bar on the strip. `label2` by day; a dim
  /// warm panel at night.
  public static let neutralFill = dynamic(
    light: 0x433D36, dark: 0xCAC2B6, night: 0x332D26, lightContrast: 0x332E28,
    darkContrast: 0xE2DBD1)
  /// Glyphs on `neutralFill`.
  public static let onNeutralFill = dynamic(light: 0xEDEAE4, dark: 0x131210, night: 0xCCB290)

  private static func dynamic(
    light: UInt32, dark: UInt32, night: UInt32? = nil, lightContrast: UInt32? = nil,
    darkContrast: UInt32? = nil, nightContrast: UInt32? = nil
  ) -> Color {
    Color(
      uiColor: UIColor { traits in
        let high = traits.accessibilityContrast == .high
        // A token with no Night value of its own keeps its Dark one at night.
        if traits[NightTrait.self], let night {
          return rgb(high ? (nightContrast ?? night) : night)
        }
        if traits[NightTrait.self] || traits.userInterfaceStyle == .dark {
          return rgb(high ? (darkContrast ?? dark) : dark)
        }
        return rgb(high ? (lightContrast ?? light) : light)
      })
  }

  /// A see-through tint, light at its own opacity where it has one; increased contrast makes it 8
  /// points stronger.
  private static func tint(
    light: UInt32, dark: UInt32, night: UInt32, lightAlpha: CGFloat? = nil, alpha: CGFloat
  ) -> Color {
    Color(
      uiColor: UIColor { traits in
        let more: CGFloat = traits.accessibilityContrast == .high ? 0.08 : 0
        if traits[NightTrait.self] { return rgb(night, alpha: alpha + more) }
        if traits.userInterfaceStyle == .dark { return rgb(dark, alpha: alpha + more) }
        return rgb(light, alpha: (lightAlpha ?? alpha) + more)
      })
  }

  private static func rgb(_ hex: UInt32, alpha: CGFloat = 1) -> UIColor {
    UIColor(
      red: CGFloat((hex >> 16) & 0xFF) / 255,
      green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255,
      alpha: alpha)
  }
}
