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
  @Environment(\.scenePhase) private var phase

  private let stuck: NextRoot.StuckPage?

  init(now: @escaping @Sendable () -> Date, stuck: NextRoot.StuckPage?) {
    self.stuck = stuck
    _host = State(initialValue: NextLaunch.host(clock: now).map { RealHost($0) })
  }

  var body: some View {
    Group {
      if let host, host.isKnown {
        let windows = PageWindows(runs: true)
        StageView(
          features: AllPages.list, start: .tonight, host: host,
          opened: Binding(get: { host.opened }, set: { host.opened = $0 }), sky: windows.sky
        ) {
          windows.view($0)
        }
      } else if host == nil {
        Text("The app’s parts weren’t started.").padding()
      } else if let host, host.isStuck, let stuck {
        stuck { Task { await host.tryAgain() } }
      } else if let host {
        // Not shown as pages, which would take what isn't read yet for none. The way out is here.
        VStack(spacing: 24) {
          ProgressView("Still reading your plan…")
          Button("It’s urgent") {
            Task { _ = await host.carryOut(.send(.lock(.unlock(.urgent)))) }
          }
        }
      }
    }
    .task { await host?.read() }
    .onChange(of: phase) { _, phase in
      if phase == .active { Task { await host?.read() } }
    }
    // Files can be opened again, so what couldn't be saved is saved now.
    .onReceive(
      NotificationCenter.default.publisher(
        for: UIApplication.protectedDataDidBecomeAvailableNotification)
    ) { _ in Task { await host?.read() } }
  }
}

@MainActor @Observable private final class RealHost: StageHost {
  let app: AppHost
  /// The stage empties it once the page is open.
  var opened: PageID?
  /// Turns over after each step, so that the page is read again.
  private var steps = 0

  init(_ app: AppHost) { self.app = app }

  var isKnown: Bool {
    _ = steps
    return app.isKnown
  }

  var isStuck: Bool {
    _ = steps
    return app.isStuck
  }

  func tryAgain() async {
    NextLaunch.readAgain()
    app.waitAgain()
    steps += 1
    await read()
  }

  /// What's ready first, and then whatever was still being read.
  func read() async {
    await app.refresh()
    steps += 1
    await app.fillIn { [weak self] in self?.steps += 1 }
    steps += 1
  }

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
