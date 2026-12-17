import SwiftUI
import TollCore
import TollUI

/// Tonight's sky (D144, D145): the top of Your sky carried down behind the bar and the state,
/// under the status bar, giving way to the page before the strip. Its stars and gradient are
/// still; in Dark a nebula of the hour's colours drifts a few points over tens of seconds (design
/// §2.5), and holds still while a lock is on (D155), with Reduce Motion, in Low Power Mode, while
/// Dusk is off, and whenever Tonight isn't on screen (`TonightNebula.moves`). Its light is the one Tonight opened with,
/// kept until it appears again or the app comes back, so the sky never changes hour while
/// someone looks at it. Hidden from VoiceOver, and gone with Increase Contrast or Reduce
/// Transparency, where the words stand on the plain page.
struct TonightSkyLayer: ViewModifier {
  let sky: TonightSky
  /// The whole screen's height, status bar and tab bar included, and the status bar's.
  let screen: CGFloat
  let statusBar: CGFloat
  var lowPower = false
  /// How far Tonight is pulled past its top: the sky goes on above its edge (D154).
  var pull = SkyPull.still
  var demoPull: CGFloat = 0
  @State private var light: TonightSky.Light?
  @State private var appeared = false
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.colorScheme) private var scheme
  @Environment(\.scenePhase) private var scenePhase

  /// The sky's share of the screen; the page has the rest.
  static let share: CGFloat = 0.7

  func body(content: Content) -> some View {
    content
      .backgroundPreferenceValue(TonightSkyClearKey.self) { anchors in
        Group {
          if contrast != .increased && !reduceTransparency {
            GeometryReader { proxy in
              let palette = TonightSkyColor.palette(
                sky, light: light ?? sky.light, dark: scheme == .dark)
              TonightSkyArt(
                sky: sky, light: light ?? sky.light, screen: screen, statusBar: statusBar,
                clear: anchors.map { proxy[$0] },
                moves: TonightNebula.moves(
                  sky: sky, dark: scheme == .dark,
                  onScreen: appeared && scenePhase == .active, reduceMotion: reduceMotion,
                  lowPower: lowPower)
              )
              .frame(width: proxy.size.width, height: screen * (palette.reach ?? Self.share))
              .offset(y: -statusBar)
              // The gap a pull opens, above the sky's edge: its own top colour, its stars in Dark.
              PulledSkyAbove(
                colour: palette.stops.first?.colour ?? TollColor.bg,
                star: scheme == .dark ? TonightSkyColor.star : nil, pull: pull, demo: demoPull,
                top: statusBar
              )
              .frame(width: proxy.size.width)
            }
          }
        }
      }
      .onAppear {
        light = sky.light
        appeared = true
      }
      .onDisappear { appeared = false }
      .onChange(of: scenePhase) { _, phase in
        if phase == .active { light = sky.light }
      }
  }
}

/// The frames Tonight's sky keeps its stars, its dust and its nebula's light out of.
struct TonightSkyClearKey: PreferenceKey {
  static var defaultValue: [Anchor<CGRect>] { [] }

  static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
    value += nextValue()
  }
}

extension View {
  /// Tonight's sky draws no star behind this, and its nebula thins away around it (D144, D145):
  /// its words keep their contrast.
  func keepsSkyClear() -> some View {
    anchorPreference(key: TonightSkyClearKey.self, value: .bounds) { [$0] }
  }
}
