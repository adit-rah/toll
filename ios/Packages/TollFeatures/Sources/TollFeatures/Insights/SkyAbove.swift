import SwiftUI
import TollCore
import TollUI

/// What a pull past the top of Tonight or Your sleep opens (D154, the founder's request): the sky
/// going on above its edge, its own top colour, with two layers of stars that come down at their
/// own depths (`Overscroll`), so the space above has depth. Exactly the gap's size: nothing is
/// drawn while nothing is pulled, and each layer is drawn once and only moved while pulling.
/// Hidden from VoiceOver. In Light, Tonight has no sky, so a pull there opens only the page (D167).
struct SkyAbove: View {
  let colour: Color
  let star: Color
  let pull: CGFloat
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    if pull > 0 {
      GeometryReader { proxy in
        ZStack(alignment: .topLeading) {
          colour
          ForEach([false, true], id: \.self) { near in
            SkyAboveLayer(near: near, colour: star, width: proxy.size.width)
              .equatable()
              .offset(
                y: CGFloat(
                  Overscroll.shift(pull: Double(pull), near: near, reduceMotion: reduceMotion)
                    - TollConfig.defaults.sky.overscrollField))
          }
        }
      }
      .frame(height: pull)
      .clipped()
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
  }
}

/// How far a tab is pulled past its top (D154). Kept out of the tab's own state and read only by
/// `PulledSkyAbove`: the pull changes every frame, and as the tab's state it ran the whole tab's
/// body each frame (Your sleep's ranges and sky included) to move this one view (D158).
@MainActor @Observable
final class SkyPull {
  var value: CGFloat = 0
  /// For a sky that's never pulled.
  static let still = SkyPull()
}

/// `SkyAbove` at the pull, moved up by it from `top`: the one view a pull updates.
struct PulledSkyAbove: View {
  let colour: Color
  let star: Color
  let pull: SkyPull
  /// Demo renders open pulled this far (`skyDemoPull`).
  var demo: CGFloat = 0
  var top: CGFloat = 0

  var body: some View {
    let pulled = max(pull.value, demo)
    SkyAbove(colour: colour, star: star, pull: pulled)
      .offset(y: -top - pulled)
  }
}

/// One layer of the space's stars, drawn once: its body doesn't change with the pull, only where
/// it sits does.
private struct SkyAboveLayer: View, Equatable {
  let near: Bool
  let colour: Color
  let width: CGFloat

  var body: some View {
    let height = CGFloat(TollConfig.defaults.sky.overscrollField)
    Canvas { context, size in
      for star in Overscroll.field() where star.near == near {
        let r = CGFloat(star.radius)
        let point = CGPoint(x: CGFloat(star.x) * size.width, y: CGFloat(star.y) * size.height)
        context.fill(
          Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
          with: .color(colour.opacity(star.brightness)))
      }
    }
    .frame(width: width, height: height)
  }
}

extension EnvironmentValues {
  /// Demo renders open pulled this far past the top, to show the space above the sky (D154).
  @Entry var skyDemoPull: CGFloat = 0
  /// Demo renders open Your sleep scrolled this far down (`DemoScenario.scrolled`).
  @Entry var sleepDemoScroll: CGFloat?
}
