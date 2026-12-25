import Promises
import Stage
import StageRules
import SwiftUI

/// What a render of the new app opens on: `new-<what>`, such as `new-home` (docs/renders.md). Each is
/// a page written as data, drawn by the stage.
public struct NextRoot: View {
  let scene: DemoScene

  /// Nil when the launch didn't ask for the new app.
  public init?(arguments: [String]) {
    guard let flag = arguments.firstIndex(of: "-TollDemo"), arguments.indices.contains(flag + 1),
      arguments[flag + 1].hasPrefix("new-")
    else { return nil }
    scene = DemoScene(rawValue: String(arguments[flag + 1].dropFirst(4))) ?? .parts
  }

  public var body: some View {
    StageView(
      features: FeatureList().adding(DemoPages.self), start: PageID(scene.rawValue),
      host: DemoHost(scene)
    ) {
      PlainBackdrop($0)
    }
  }
}
