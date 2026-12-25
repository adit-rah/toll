import Next
import SwiftUI

/// The one window: the new app, or what a render asks for (docs/renders.md).
public struct RootView: View {
  public init() {}

  public var body: some View {
    if let render = NextRoot(arguments: CommandLine.arguments) {
      render
    } else {
      NextRoot(
        timeZone: TimeZone.current.identifier, now: { Date() },
        endOldLock: { await OldLock.end() })
    }
  }
}
