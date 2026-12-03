import SwiftUI
import TollCore
import TollUI

/// Dawn's light (D123, design §2.5): black, then a glow rising from the bottom edge as the colour
/// warms from deep red through amber to warm white, with the whole screen catching up until it's
/// the colour edge to edge. Reduce Motion warms the whole screen evenly, with no glow rising.
/// Drawn from a `DawnLight`, never animated.
struct DawnGlow: View {
  let light: DawnLight
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let color = DawnColor.light(light.warmth)
    ZStack {
      DawnColor.night
      if light.phase != .dark {
        if reduceMotion {
          color.opacity(light.progress)
        } else {
          color.opacity(light.wash)
          LinearGradient(
            stops: [
              .init(color: color, location: 0),
              .init(color: color.opacity(0.55), location: light.glow * 0.5),
              .init(color: color.opacity(0), location: max(0.001, light.glow)),
            ],
            startPoint: .bottom, endPoint: .top)
        }
      }
    }
    .ignoresSafeArea()
    .accessibilityHidden(true)
  }
}
