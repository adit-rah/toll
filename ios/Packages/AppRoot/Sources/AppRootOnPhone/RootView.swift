import Next
import PlainPages
import RunningApp
import Stage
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
      withLastSteps(bare)
    } else if let render = NextRoot(arguments: CommandLine.arguments, clock: { Date() }) {
      render
    } else if let bare = Launch.here.bare {
      withLastSteps(bare)
    } else {
      let developers = Developers(
        timeZone: TimeZone.current.identifier, now: { Date() }, lock: lock())
      RealPages(
        now: { Date() }, stuck: { AnyView(StuckPage(tryAgain: $0)) },
        developerPage: developers.page
      )
      .developersListening()
      .environment(
        \.appIcons, { AnyView(AppIconRow(apps: $0, shown: $1, size: $2, between: $3)) }
      )
      .environment(\.appRows, { AnyView(AppRows(apps: $0, look: $1)) })
      .task(id: phase) {
        guard phase == .active, await Launch.here.firstPageStays() else { return }
        // Not in the task of the page, which is called off when it goes.
        Task.detached(priority: .utility) { await AppsAgain.read() }
      }
    }
  }

  /// The button has room of its own, so that at the largest text it never lies over the page's.
  private func withLastSteps(_ bare: BareApp) -> some View {
    VStack(spacing: 0) {
      PlainPage(bare)
      SendLastSteps()
    }
  }
}

/// Under the bare page while the app isn't finished: what the runs that failed did, for whoever builds
/// it. Nothing is read until it's tapped.
private struct SendLastSteps: View {
  var body: some View {
    Button {
      Task { PlainPhone().share([await AppRun.lastSteps(at: Date())]) }
    } label: {
      Text(verbatim: "Send the report").frame(minHeight: 44).contentShape(.rect)
    }
  }
}
