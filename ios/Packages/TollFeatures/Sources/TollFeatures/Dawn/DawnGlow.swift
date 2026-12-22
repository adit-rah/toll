import SwiftUI
import TollCore
import TollUI

/// Dawn's light (D123, design §2.5): black, then a GPU-rendered curved solar horizon glow following
/// a Planckian-inspired crimson-to-daylight curve with zero-banding TPDF dithering. Reduce Motion
/// warms the whole screen evenly. A plain gradient sits beneath as a software-renderer fallback.
struct DawnGlow: View {
  let light: DawnLight
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      if light.phase == .dark {
        DawnColor.night
      } else {
        let color = DawnColor.light(light.warmth)
        ZStack {
          DawnColor.night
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
        .colorEffect(
          DuskShader.dawn(
            size: size, progress: light.progress, wash: light.wash, warmth: light.warmth,
            reduceMotion: reduceMotion))
      }
    }
    .ignoresSafeArea()
    .accessibilityHidden(true)
  }
}
