import SwiftUI
import TollCore
import TollUI

/// Tonight's sky (D144): behind the bar and the state, under the status bar, giving
/// way to the page before the strip. Drawn once, still: no timer, twinkle or drift (design §2.5).
/// Its light is the one Tonight opened with, kept until it appears again or the app comes back, so
/// the sky never changes while someone looks at it. Hidden from VoiceOver, and gone with Increase
/// Contrast or Reduce Transparency, where the words stand on the plain page.
struct TonightSkyLayer: ViewModifier {
  let sky: TonightSky
  /// The whole screen's height, status bar and tab bar included, and the status bar's.
  let screen: CGFloat
  let statusBar: CGFloat
  @State private var light: TonightSky.Light?
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.scenePhase) private var scenePhase

  /// The sky's share of the screen; the page has the rest.
  static let share: CGFloat = 0.7

  func body(content: Content) -> some View {
    content
      .backgroundPreferenceValue(TonightSkyClearKey.self) { anchors in
        Group {
          if contrast != .increased && !reduceTransparency {
            GeometryReader { proxy in
              TonightSkyBackdrop(
                sky: sky, light: light ?? sky.light, statusBar: statusBar,
                clear: anchors.map { proxy[$0] }
              )
              .frame(width: proxy.size.width, height: screen * Self.share)
              .offset(y: -statusBar)
            }
          }
        }
      }
      .onAppear { light = sky.light }
      .onChange(of: scenePhase) { _, phase in
        if phase == .active { light = sky.light }
      }
  }
}

/// The gradient and the stars. Stars sit under the status bar's room, never in it, and keep out
/// from behind whatever Tonight marked with `keepsSkyClear` (`TonightSky.clear`).
struct TonightSkyBackdrop: View {
  let sky: TonightSky
  let light: TonightSky.Light
  let statusBar: CGFloat
  /// Tonight's words and controls, in points from just under the status bar.
  let clear: [CGRect]
  @Environment(\.colorScheme) private var scheme

  /// Where the sky reaches its middle colour, and where its stars end, as shares of its height.
  private static let middle: CGFloat = 0.55
  private static let starsEnd: CGFloat = 0.95

  var body: some View {
    Canvas { context, size in
      let palette = TonightSkyColor.palette(light, dark: scheme == .dark)
      context.fill(
        Path(CGRect(origin: .zero, size: size)),
        with: .linearGradient(
          Gradient(stops: [
            .init(color: palette.top, location: 0),
            .init(color: palette.middle, location: Self.middle),
            .init(color: TollColor.bg, location: 1),
          ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
      let field = CGSize(width: size.width, height: size.height * Self.starsEnd - statusBar)
      let boxes = clear.map {
        TonightSky.Box(
          x: Double($0.minX), y: Double($0.minY), width: Double($0.width),
          height: Double($0.height))
      }
      let stars = sky.stars(in: light, dark: scheme == .dark)
      for star in TonightSky.clear(
        stars, width: Double(field.width), height: Double(field.height), of: boxes)
      {
        let point = CGPoint(
          x: CGFloat(star.x) * field.width, y: statusBar + CGFloat(star.y) * field.height)
        let r = CGFloat(star.radius)
        let opacity = star.brightness * fade(point.y / size.height)
        if star.glow {
          // A very soft glow, well inside the room kept clear around words.
          let halo = r * 3.5
          context.fill(
            Path(
              ellipseIn: CGRect(
                x: point.x - halo, y: point.y - halo, width: halo * 2, height: halo * 2)),
            with: .radialGradient(
              Gradient(colors: [
                TonightSkyColor.star.opacity(opacity * 0.22), TonightSkyColor.star.opacity(0),
              ]), center: point, startRadius: r * 0.5, endRadius: halo))
        }
        context.fill(
          Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
          with: .color(TonightSkyColor.star.opacity(opacity)))
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  /// Stars fade with the sky as it gives way to the page.
  private func fade(_ share: CGFloat) -> Double {
    Double(min(1, max(0, (Self.starsEnd - share) / (Self.starsEnd - Self.middle))))
  }
}

/// The frames Tonight's sky keeps its stars out of.
struct TonightSkyClearKey: PreferenceKey {
  static var defaultValue: [Anchor<CGRect>] { [] }

  static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
    value += nextValue()
  }
}

extension View {
  /// Tonight's sky draws no star behind this (D144): its words keep their contrast.
  func keepsSkyClear() -> some View {
    anchorPreference(key: TonightSkyClearKey.self, value: .bounds) { [$0] }
  }
}
