import Next
import PlainPages
import SwiftUI

/// The one window: the new app, the bare page when that didn't open, or what a render asks for
/// (docs/renders.md).
public struct RootView: View {
  let lock: () -> AnyView
  @Environment(\.scenePhase) private var phase

  /// `lock` is the page to try the lock on.
  public init(lock: @escaping () -> AnyView) { self.lock = lock }

  public var body: some View {
    if let bare = BareApp.forRender {
      PlainPage(bare).safeAreaInset(edge: .bottom) { SendLastSteps() }
    } else if let render = NextRoot(arguments: CommandLine.arguments) {
      render
    } else if let bare = Launch.here.bare {
      PlainPage(bare).safeAreaInset(edge: .bottom) { SendLastSteps() }
    } else {
      NextRoot(
        timeZone: TimeZone.current.identifier, now: { Date() }, lock: lock(),
        stuck: { AnyView(StuckPage(tryAgain: $0)) }
      )
      .task(id: phase) { if phase == .active { await Launch.here.firstPageStays() } }
    }
  }
}

/// Under the bare page while the app isn't finished: what the runs that failed did, for whoever builds
/// it. Nothing is read until it's tapped.
private struct SendLastSteps: View {
  var body: some View {
    Button {
      Task { PlainPhone().share([await NextLaunch.lastSteps(at: Date())]) }
    } label: {
      Text(verbatim: "Send the report").frame(minHeight: 44).contentShape(.rect)
    }
  }
}
