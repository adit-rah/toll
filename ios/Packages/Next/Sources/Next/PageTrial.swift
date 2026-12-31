import AllPages
import Observation
import Pages
import Promises
import RunningApp
import Stage
import StageRules
import StartKeepers
import SwiftUI
import TryPages
import WindowDrawing

/// The pages of every feature, from one of them on, over stand-ins that keep what's done to them.
struct PageTrial: View {
  private let page: PageID
  private let runs: Bool
  @State private var host: TrialHost

  /// A render passes a clock that's stopped, and `runs` false, so two of them match.
  init(_ scenario: Scenario, clock: @escaping @Sendable () -> Date, runs: Bool = true) {
    page = scenario.page
    self.runs = runs
    _host = State(initialValue: TrialHost(StandInApp(scenario, clock: clock)))
  }

  var body: some View {
    if AllPages.ids.contains(page) || NotBuilt.pages.contains(page) {
      let windows = PageWindows(runs: runs)
      StageView(
        features: AllPages.list.adding(NotBuilt.self), start: page, host: host,
        opened: $host.opened, sky: windows.sky
      ) {
        windows.view($0)
      }
      .readiesWindows()
    } else {
      Text("No feature draws “\(page.rawValue)” yet.").padding()
    }
  }
}

extension AllPages {
  static var ids: [PageID] { features.flatMap { $0.pages } }
}

@MainActor @Observable final class TrialHost: StageHost {
  let revision = 0
  private let app: StandInApp
  private var seen = 0
  /// The stage empties it once the page is open.
  var opened: PageID?

  init(_ app: StandInApp) { self.app = app }

  func snapshot() -> Snapshot { app.snapshot() }

  func carryOut(_ step: PageStep) async -> PageInput? {
    let answer = await app.carryOut(step)
    if let asked = app.toOpen, asked.count != seen {
      seen = asked.count
      opened = asked.page
    }
    return answer
  }

  func dimScreen() {}
}
