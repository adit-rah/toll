import Next
import SwiftUI

/// The one window: the new app, or what a render asks for (docs/renders.md).
public struct RootView: View {
  let lock: AnyView

  /// `lock` is the page to try the lock on.
  public init(lock: AnyView) { self.lock = lock }

  public var body: some View {
    if let render = NextRoot(arguments: CommandLine.arguments) {
      render
    } else {
      NextRoot(timeZone: TimeZone.current.identifier, now: { Date() }, lock: lock)
    }
  }
}
