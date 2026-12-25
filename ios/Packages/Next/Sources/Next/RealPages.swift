import AllPages
import Observation
import Promises
import Stage
import Start
import SwiftUI
import UIKit

/// The pages of every feature over the app's own parts. Whatever is still made up is on the start's
/// stand-in list.
struct RealPages: View {
  @State private var host: RealHost?
  @State private var isReady = false
  @Environment(\.scenePhase) private var phase

  init(now: @escaping @Sendable () -> Date) {
    _host = State(initialValue: NextLaunch.host(clock: now).map(RealHost.init))
  }

  var body: some View {
    Group {
      if let host, isReady {
        let windows = PageWindows(runs: true)
        StageView(
          features: AllPages.list, start: .tonight, host: host,
          opened: Binding(get: { host.opened }, set: { host.opened = $0 }), ink: windows.ink
        ) {
          windows.view($0)
        }
      } else if host == nil {
        Text("The app’s parts weren’t started.").padding()
      } else {
        ProgressView()
      }
    }
    .task {
      await host?.app.refresh()
      isReady = true
    }
    .onChange(of: phase) { _, phase in
      if phase == .active { Task { await host?.app.refresh() } }
    }
  }
}

@MainActor @Observable private final class RealHost: StageHost {
  let app: AppHost
  /// The stage empties it once the page is open.
  var opened: PageID?
  /// Turns over after each step, so that the page is read again.
  private var steps = 0

  init(_ app: AppHost) { self.app = app }

  func snapshot() -> Snapshot {
    _ = steps
    return app.snapshot()
  }

  func carryOut(_ step: PageStep) async -> PageInput? {
    let answer = await app.carryOut(step)
    if let page = app.toOpen {
      app.toOpen = nil
      opened = page
    }
    steps += 1
    return answer
  }

  func dimScreen() {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    scenes.first?.screen.brightness = 0
  }
}
