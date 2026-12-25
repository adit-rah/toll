import Promises
import Stage
import StageRules
import SwiftUI

/// The stage on made-up pages, at a made-up moment.
struct PagesDemo: View {
  let scene: DemoScene

  var body: some View {
    let windows = PageWindows(runs: false)
    StageView(
      features: FeatureList().adding(DemoPages.self), start: PageID(scene.rawValue),
      host: DemoHost(scene), ink: windows.ink
    ) {
      windows.view($0)
    }
  }
}
