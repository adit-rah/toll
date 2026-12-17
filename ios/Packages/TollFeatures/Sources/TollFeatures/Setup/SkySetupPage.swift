import SwiftUI
import TollCore
import TollUI

/// A setup screen on Tonight's sky (D156): Welcome and Ready. The sky is Tonight's own layer
/// (`TonightSkyLayer`), set the way Tonight sets it, so its colours, stars, dust and nebula, and
/// the rules for each (D144, D145: the nebula holds still with Reduce Motion, in Low Power Mode
/// and off screen; Light, Increase Contrast and Reduce Transparency leave the plain page, D167),
/// are Tonight's. Where the words scroll (accessibility sizes) the sky scrolls with them and a pull past
/// the top shows more of it (D154); otherwise the bar at the bottom is clear, so the sky runs
/// behind it into the page. The screen hides the navigation bar and keeps its room in `content`.
struct SkySetupPage<Content: View, Bar: View>: View {
  let sky: TonightSky
  let scrolls: Bool
  var endsWithLink = false
  var lowPower = false
  @ViewBuilder let content: Content
  @ViewBuilder let bar: Bar
  /// Read only by the sky's space above (`SkyPull`, D158), so a pull doesn't run this body.
  @State private var pull = SkyPull()
  @Environment(\.skyDemoPull) private var demoPull

  var body: some View {
    GeometryReader { proxy in
      let layer = TonightSkyLayer(
        sky: sky,
        screen: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom,
        statusBar: proxy.safeAreaInsets.top, lowPower: lowPower, pull: pull, demoPull: demoPull)
      if scrolls {
        ScrollView {
          content
            .frame(maxWidth: .infinity, alignment: .leading)
            .tollGutter()
            .modifier(layer)
            .offset(y: demoPull)
        }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
          CGFloat(
            Overscroll.pull(
              offset: Double(geometry.contentOffset.y), topInset: Double(geometry.contentInsets.top)
            ))
        } action: { _, now in
          pull.value = now
        }
        .tollBottomBar(endsWithLink: endsWithLink) { VStack(spacing: 0) { bar } }
      } else {
        content
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
          .tollGutter()
          .tollBottomBar(background: .clear, endsWithLink: endsWithLink) {
            VStack(spacing: 0) { bar }
          }
          .modifier(layer)
      }
    }
    .background(TollColor.bg)
    .toolbar(.hidden, for: .navigationBar)
  }
}
