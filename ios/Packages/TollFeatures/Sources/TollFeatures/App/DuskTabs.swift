import SwiftUI
import TollCore
import TollUI

/// The three tabs (D63). Tonight is a glance: the state, the day strip and the unlocks. Your sleep
/// holds the week and the trends (#88). Blocks holds every block, Sleep included, so Home no longer
/// carries them. Settings stays the gear on Tonight.
enum DuskTab: Hashable {
  case tonight, sleep, blocks
}

struct DuskTabs<Tonight: View>: View {
  @Binding var tab: DuskTab
  @Binding var tonightPath: [HomeRoute]
  @Binding var blocksPath: [HomeRoute]
  let model: AppModel
  /// Demo launches show their fixture's nights; the live app builds them in the tab (`SleepTab`).
  var demoSleep: YourSleep?
  let openPurchase: () -> Void
  /// Counts each time last night's star asks for Your sleep (D155): it opens at the sky.
  var toSky = 0
  @ViewBuilder let tonight: Tonight

  var body: some View {
    TabView(selection: $tab) {
      Tab(Copy.Tabs.tonight, systemImage: TollSymbol.sleep.name, value: DuskTab.tonight) {
        NavigationStack(path: $tonightPath) {
          tonight
            .homeNavigation()
            .navigationDestination(for: HomeRoute.self) { route in
              HomeDestination(model: model, route: route, openPurchase: openPurchase)
            }
        }
      }
      Tab(Copy.Tabs.sleep, systemImage: TollSymbol.sky.name, value: DuskTab.sleep) {
        NavigationStack {
          SleepTab(model: model, demo: demoSleep, toSky: toSky)
        }
      }
      Tab(Copy.Tabs.blocks, systemImage: TollSymbol.blocks.name, value: DuskTab.blocks) {
        NavigationStack(path: $blocksPath) {
          BlocksView(model: model)
            .navigationDestination(for: HomeRoute.self) { route in
              HomeDestination(model: model, route: route, openPurchase: openPurchase)
            }
        }
      }
    }
    .tint(TollColor.accent)
    // Apple's report needs Screen Time, and a night that has ended (#65).
    .environment(
      \.afterBedNight,
      model.screenTime == .approved
        ? AfterBed.lastNight(model.state, now: model.now, calendar: .current) : nil)
  }
}

/// Your sleep's snapshot is built here, in its own tab, not by the view above the tabs: it's the
/// costliest to build (a year of nights takes tens of milliseconds), and Tonight's first frame and
/// every change while on Tonight needn't wait for it (D158). Built again when what it reads
/// changes, and each time the tab appears or Dusk comes back in a new minute, as it was when built
/// above the tabs, so the week and the nights follow the clock.
private struct SleepTab: View {
  let model: AppModel
  let demo: YourSleep?
  let toSky: Int
  @State private var shown = Date()
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    // Read so that a new `shown` builds it again; the clock itself is always now.
    let now = max(shown, Date())
    InsightsView(
      sleep: demo
        ?? YourSleep(
          state: model.state, log: model.log, history: model.history, now: now,
          calendar: .current, model: model.sleepModel),
      toSky: toSky
    )
    .onAppear(perform: show)
    .onChange(of: scenePhase) { _, phase in if phase == .active { show() } }
  }

  /// Only in a new minute: the first appearance has just built it.
  private func show() {
    let now = Date()
    if !Calendar.current.isDate(shown, equalTo: now, toGranularity: .minute) { shown = now }
  }
}
