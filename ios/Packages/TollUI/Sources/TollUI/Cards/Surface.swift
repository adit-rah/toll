import SwiftUI

/// Physical elevation of a surface for directional specular bevels and ambient occlusion.
public enum SurfaceElevation: Sendable {
  /// Standard grouped content cards.
  case card
  /// Higher floating sheets, popovers, and featured hero plates.
  case elevated
  /// Small floating controls (pills, quiet action tags) harmonizing with iOS 26 chrome.
  case control
  /// Inset wells or tracks: no outer drop shadow, subtle inner grounding only.
  case recessed
}

extension View {
  /// A card's ground with physically grounded lighting: directional overhead specular rim bevel,
  /// subtle top surface sheen, and soft ambient occlusion contact shadows (strictly zero shadow or
  /// bright catchlights in Night mode, D166).
  public func tollSurface<S: InsettableShape>(
    _ shape: S, fill: Color = TollColor.surface, elevation: SurfaceElevation = .card
  ) -> some View {
    modifier(SurfaceGround(shape: shape, fill: fill, elevation: elevation))
  }

  /// The card's shape at the canvas's radius.
  public func tollSurface(
    fill: Color = TollColor.surface, elevation: SurfaceElevation = .card
  ) -> some View {
    tollSurface(
      RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous), fill: fill,
      elevation: elevation)
  }
}

private struct SurfaceGround<S: InsettableShape>: ViewModifier {
  let shape: S
  let fill: Color
  let elevation: SurfaceElevation
  @Environment(\.displayScale) private var scale
  @Environment(\.colorScheme) private var scheme
  @Environment(\.night) private var isNight
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.tiltSource) private var tiltSource

  func body(content: Content) -> some View {
    let high = contrast == .increased
    let dark = scheme == .dark
    content
      .background { background(shape: shape, high: high, dark: dark) }
      .overlay { bevel(shape: shape, high: high, dark: dark) }
  }

  @ViewBuilder
  private func background(shape: S, high: Bool, dark: Bool) -> some View {
    let base = shape.fill(fill)
    if isNight {
      base
    } else if elevation == .recessed {
      base.overlay {
        if !high {
          shape.fill(
            LinearGradient(
              colors: [Color.black.opacity(dark ? 0.24 : 0.05), .clear],
              startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.45)))
        }
      }
    } else {
      let shadowed = base
        .modifier(SurfaceShadow(elevation: elevation, dark: dark, enabled: !high))
      if high {
        shadowed
      } else {
        shadowed.overlay {
          shape.fill(sheen(dark: dark))
        }
      }
    }
  }

  private func sheen(dark: Bool) -> LinearGradient {
    if dark {
      let topAlpha: Double = elevation == .elevated ? 0.04 : elevation == .control ? 0.036 : 0.028
      return LinearGradient(
        stops: [
          .init(color: Color(red: 0.96, green: 0.91, blue: 0.84).opacity(topAlpha), location: 0),
          .init(color: .clear, location: 0.42),
        ],
        startPoint: UnitPoint(x: 0.5 + (tiltSource?.x ?? 0) * 0.2, y: 0),
        endPoint: .bottom)
    }
    let topAlpha: Double = elevation == .elevated ? 0.18 : elevation == .control ? 0.16 : 0.14
    return LinearGradient(
      stops: [
        .init(color: Color(red: 0.99, green: 0.98, blue: 0.96).opacity(topAlpha), location: 0),
        .init(color: .clear, location: 0.24),
      ],
      startPoint: UnitPoint(x: 0.5 + (tiltSource?.x ?? 0) * 0.18, y: 0),
      endPoint: .bottom)
  }

  private func bevel(shape: S, high: Bool, dark: Bool) -> some View {
    let width = 1 / scale
    let start = UnitPoint(x: 0.5 + (isNight ? 0 : (tiltSource?.x ?? 0) * 0.25), y: 0)
    let end = UnitPoint(x: 0.5 - (isNight ? 0 : (tiltSource?.x ?? 0) * 0.25), y: 1)

    if isNight {
      return shape.strokeBorder(
        LinearGradient(
          colors: [TollColor.separator.opacity(0.85), TollColor.separator.opacity(0.45)],
          startPoint: .top, endPoint: .bottom),
        lineWidth: width)
    }
    if high {
      return shape.strokeBorder(
        LinearGradient(
          colors: [TollColor.separator, TollColor.separator],
          startPoint: .top, endPoint: .bottom),
        lineWidth: width)
    }
    if dark {
      let topAlpha: Double =
        elevation == .recessed
        ? 0.04 : (elevation == .control || elevation == .elevated ? 0.22 : 0.16)
      return shape.strokeBorder(
        LinearGradient(
          stops: [
            .init(color: Color(red: 0.95, green: 0.90, blue: 0.83).opacity(topAlpha), location: 0),
            .init(color: TollColor.separator, location: 0.45),
            .init(color: Color(red: 0.04, green: 0.04, blue: 0.03).opacity(0.65), location: 1),
          ],
          startPoint: start, endPoint: end),
        lineWidth: width)
    }
    return shape.strokeBorder(
      LinearGradient(
        stops: [
          .init(color: Color(red: 0.99, green: 0.98, blue: 0.95).opacity(0.58), location: 0),
          .init(color: TollColor.separator, location: 0.48),
          .init(color: Color(red: 0.72, green: 0.69, blue: 0.63), location: 1),
        ],
        startPoint: start, endPoint: end),
      lineWidth: width)
  }
}

private struct SurfaceShadow: ViewModifier {
  let elevation: SurfaceElevation
  let dark: Bool
  let enabled: Bool

  func body(content: Content) -> some View {
    if !enabled {
      content
    } else if dark {
      let ambient: (Double, CGFloat, CGFloat) =
        switch elevation {
        case .elevated: (0.30, 18, 8)
        case .control: (0.20, 6, 2)
        case .card, .recessed: (0.24, 12, 5)
        }
      content
        .shadow(color: .black.opacity(0.38), radius: 2, y: 1)
        .shadow(color: .black.opacity(ambient.0), radius: ambient.1, y: ambient.2)
    } else {
      let umber = Color(red: 0.20, green: 0.15, blue: 0.09)
      let ambient: (Double, CGFloat, CGFloat) =
        switch elevation {
        case .elevated: (0.068, 14, 6)
        case .control: (0.045, 5, 2)
        case .card, .recessed: (0.055, 10, 4)
        }
      content
        .shadow(color: umber.opacity(0.07), radius: 1.5, y: 1)
        .shadow(color: umber.opacity(ambient.0), radius: ambient.1, y: ambient.2)
    }
  }
}
