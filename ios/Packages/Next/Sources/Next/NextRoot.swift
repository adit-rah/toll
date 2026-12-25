import Promises
import Stage
import StageRules
import SwiftUI

/// What a render of the new app opens on: `new-<what>`, such as `new-home` (docs/renders.md). Each is
/// a page written as data, drawn by the stage.
public struct NextRoot: View {
  let name: String

  /// Nil when the launch didn't ask for the new app.
  public init?(arguments: [String]) {
    guard let flag = arguments.firstIndex(of: "-TollDemo"), arguments.indices.contains(flag + 1),
      arguments[flag + 1].hasPrefix("new-")
    else { return nil }
    name = String(arguments[flag + 1].dropFirst(4))
  }

  public var body: some View {
    if name == "type" {
      TypeSample()
    } else if let window = WindowScene(name) {
      window
    } else {
      let scene = DemoScene(rawValue: name) ?? .parts
      let windows = PageWindows(runs: false)
      StageView(
        features: FeatureList().adding(DemoPages.self), start: PageID(scene.rawValue),
        host: DemoHost(scene), ink: windows.ink
      ) {
        windows.view($0)
      }
    }
  }
}
