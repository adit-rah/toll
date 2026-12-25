import AllPages
import Observation
import Promises
import Stage
import StageRules
import SwiftUI
import TryPages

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
    if AllPages.ids.contains(page) {
      let windows = PageWindows(runs: runs)
      StageView(
        features: AllPages.list, start: page, host: host, opened: host.opened, ink: windows.ink
      ) {
        windows.view($0)
      }
    } else {
      Text("No feature draws “\(page.rawValue)” yet.").padding()
    }
  }
}

extension AllPages {
  static var ids: [PageID] { features.flatMap { $0.pages } }
}

@MainActor @Observable private final class TrialHost: StageHost {
  private let app: StandInApp
  private var seen = 0
  private(set) var opened: PageID?

  init(_ app: StandInApp) { self.app = app }

  func snapshot() -> Snapshot { app.snapshot() }

  func carryOut(_ step: PageStep) async -> PageInput? {
    let answer = await app.carryOut(step)
    if let asked = app.toOpen, asked.count != seen {
      seen = asked.count
      // Cleared first, so the same page can be asked for again.
      opened = nil
      Task { opened = asked.page }
    }
    return answer
  }

  func dimScreen() {}
}
