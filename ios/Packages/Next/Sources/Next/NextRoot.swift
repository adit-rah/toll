import Look
import Promises
import StandIns
import SwiftUI
import Words

/// What a render of the new app opens on: `new-<what>`, such as `new-page-tonight` (docs/renders.md).
public struct NextRoot: View {
  let scene: String

  /// Nil when the launch didn't ask for the new app.
  public init?(arguments: [String]) {
    guard let flag = arguments.firstIndex(of: "-TollDemo"), arguments.indices.contains(flag + 1),
      arguments[flag + 1].hasPrefix("new-")
    else { return nil }
    scene = String(arguments[flag + 1].dropFirst(4))
  }

  public var body: some View {
    if scene == "type" {
      TypeSample()
    } else if let window = WindowScene(scene) {
      window
    } else {
      Text(scene)
    }
  }
}
