import SwiftUI
import TollCore
import TollUI

/// Setup's Done into Tonight (D156, design §2.5): Ready and the first Tonight stand on the same
/// sky, so only what's on it changes. Ready's words fade at once and Tonight's come in after the
/// first 100 ms, as a sheet's pages swap (`Motion.pageSwap`); behind both, the sky's colour for the
/// hour stays put, so the swap never dips to the page or the window. Reduce Motion keeps it: it's
/// already a crossfade.
struct SetupHandover<Setup: View, Tabs: View>: View {
  let finished: Bool
  let light: TonightSky.Light
  @ViewBuilder let setup: Setup
  @ViewBuilder let tabs: Tabs

  var body: some View {
    // The wash is the stack's own bottom layer, not a background: in a film of the swap, a
    // background let the window's white show through mid-fade.
    ZStack {
      TonightSkyWash(light: light).ignoresSafeArea()
      if finished {
        tabs.transition(Motion.pageSwap)
      } else {
        setup.transition(Motion.pageSwap)
      }
    }
    .animation(Motion.movement, value: finished)
  }
}

/// Tonight's sky as colour alone, where Tonight draws it (the top 70% of the screen, giving way to
/// the page), with no stars, dust or nebula: what Ready and Tonight share while one gives way to the
/// other. The plain page with Increase Contrast or Reduce Transparency, as Tonight's sky is then.
struct TonightSkyWash: View {
  let light: TonightSky.Light
  @Environment(\.colorScheme) private var scheme
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

  var body: some View {
    if contrast == .increased || reduceTransparency {
      TollColor.bg
    } else {
      GeometryReader { proxy in
        VStack(spacing: 0) {
          LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
            .frame(height: proxy.size.height * TonightSkyLayer.share)
          TollColor.bg
        }
      }
    }
  }

  /// As Tonight's sky lays them out (`TonightSkyArt`): the hour's stops, the last held to where
  /// Your sky meets its land, then the page.
  private var stops: [Gradient.Stop] {
    let palette = TonightSkyColor.palette(light, dark: scheme == .dark)
    let share = TonightSkyLayer.share
    var stops = palette.stops.map { Gradient.Stop(color: $0.colour, location: $0.at / share) }
    if let last = palette.stops.last {
      stops.append(.init(color: last.colour, location: TonightSkyColor.holdsTo / share))
    }
    stops.append(.init(color: TollColor.bg, location: 1))
    return stops
  }
}
