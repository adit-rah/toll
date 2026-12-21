import SwiftUI

/// The canvas's 54 pt button, a capsule (D160), 17 pt semibold. One main button per screen.
public struct PrimaryButtonStyle: ButtonStyle {
  public enum Tone: Sendable {
    /// Amber: the screen's main action.
    case accent
    /// `surfaceRaised` with `label` text: a second, equal choice ("Choose again").
    case neutral
    /// The warn colour on its 12% tint: "Delete block" in its sheet.
    case warn
  }

  let tone: Tone

  public init(tone: Tone = .accent) {
    self.tone = tone
  }

  public func makeBody(configuration: Configuration) -> some View {
    PrimaryButtonBody(label: configuration.label, isPressed: configuration.isPressed, tone: tone)
  }
}

private struct PrimaryButtonBody<Label: View>: View {
  let label: Label
  let isPressed: Bool
  let tone: PrimaryButtonStyle.Tone
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.colorScheme) private var scheme
  @Environment(\.night) private var isNight
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.displayScale) private var scale

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: TollRadius.button, style: .continuous)
    let dark = scheme == .dark
    let high = contrast == .increased
    label
      .tollType(.button, isEnabled ? foreground : TollColor.label2)
      .lineLimit(2)
      .multilineTextAlignment(.center)
      .padding(.horizontal, 16)
      .padding(.vertical, 8)
      .frame(maxWidth: .infinity, minHeight: 54)
      .background { fillLayer(shape: shape, dark: dark, high: high) }
      .overlay { rimLayer(shape: shape, dark: dark, high: high) }
      .opacity(isPressed ? 0.90 : 1)
      .scaleEffect(reduceMotion ? 1 : (isPressed ? 0.978 : 1))
      .offset(y: reduceMotion ? 0 : (isPressed ? 1 : 0))
      .animation(Motion.tactile, value: isPressed)
      .contentShape(shape)
  }

  @ViewBuilder
  private func fillLayer(shape: RoundedRectangle, dark: Bool, high: Bool) -> some View {
    if !isEnabled {
      shape.fill(TollColor.surfaceRaised)
    } else if isNight {
      shape.fill(background)
    } else if tone == .accent {
      let gradient =
        dark
        ? LinearGradient(
          colors: [
            Color(red: 0.941, green: 0.773, blue: 0.490),
            Color(red: 0.875, green: 0.667, blue: 0.365),
          ],
          startPoint: .top, endPoint: .bottom)
        : LinearGradient(
          colors: [
            Color(red: 0.910, green: 0.702, blue: 0.376),
            Color(red: 0.863, green: 0.620, blue: 0.282),
          ],
          startPoint: .top, endPoint: .bottom)
      let base = shape.fill(high ? AnyShapeStyle(background) : AnyShapeStyle(gradient))
      if high {
        base
      } else if dark {
        base
          .shadow(color: .black.opacity(0.30), radius: 2, y: 1)
          .shadow(
            color: TollColor.accent.opacity(isPressed ? 0.12 : 0.22),
            radius: isPressed ? 8 : 16, y: isPressed ? 2 : 6)
      } else {
        base.shadow(
          color: Color(red: 0.34, green: 0.21, blue: 0.05).opacity(isPressed ? 0.10 : 0.18),
          radius: isPressed ? 4 : 9, y: isPressed ? 1 : 3)
      }
    } else {
      let base = shape.fill(background)
      if high {
        base
      } else if dark {
        base.shadow(color: .black.opacity(0.28), radius: 6, y: 2)
      } else {
        base.shadow(color: Color(red: 0.20, green: 0.15, blue: 0.09).opacity(0.08), radius: 5, y: 2)
      }
    }
  }

  @ViewBuilder
  private func rimLayer(shape: RoundedRectangle, dark: Bool, high: Bool) -> some View {
    let width = 1 / scale
    if !isEnabled {
      shape.strokeBorder(TollColor.separator.opacity(0.6), lineWidth: width)
    } else if isNight {
      if tone == .accent {
        shape.strokeBorder(
          LinearGradient(
            colors: [
              Color(red: 0.933, green: 0.749, blue: 0.486).opacity(0.16),
              TollColor.separator.opacity(0.25),
            ],
            startPoint: .top, endPoint: .bottom),
          lineWidth: width)
      } else {
        shape.strokeBorder(TollColor.separator.opacity(0.65), lineWidth: width)
      }
    } else if tone == .accent {
      if high {
        shape.strokeBorder(TollColor.accent.opacity(0.45), lineWidth: width)
      } else if dark {
        shape.strokeBorder(
          LinearGradient(
            stops: [
              .init(color: .white.opacity(0.40), location: 0),
              .init(color: .clear, location: 0.5),
              .init(color: .black.opacity(0.16), location: 1),
            ],
            startPoint: .top, endPoint: .bottom),
          lineWidth: width)
      } else {
        shape.strokeBorder(
          LinearGradient(
            colors: [Color.white.opacity(0.38), TollColor.accent.opacity(0.28)],
            startPoint: .top, endPoint: .bottom),
          lineWidth: width)
      }
    } else {
      shape.strokeBorder(
        LinearGradient(
          colors: [
            Color.white.opacity(dark ? 0.14 : 0.65),
            TollColor.separator.opacity(0.6),
          ],
          startPoint: .top, endPoint: .bottom),
        lineWidth: width)
    }
  }

  private var foreground: Color {
    switch tone {
    case .accent: TollColor.onAccentFill
    case .neutral: TollColor.label
    case .warn: TollColor.warn
    }
  }

  private var background: Color {
    switch tone {
    case .accent: TollColor.accentFill
    case .neutral: TollColor.surfaceRaised
    case .warn: TollColor.warnSoft
    }
  }
}
