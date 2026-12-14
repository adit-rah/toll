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
      Tab(Copy.Tabs.sleep, systemImage: TollSymbol.insights.name, value: DuskTab.sleep) {
        NavigationStack {
          SleepTab(model: model, demo: demoSleep)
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
/// every change while on Tonight needn't wait for it (D158). Built again only when what it reads
/// changes.
private struct SleepTab: View {
  let model: AppModel
  let demo: YourSleep?

  var body: some View {
    InsightsView(
      sleep: demo
        ?? YourSleep(
          state: model.state, log: model.log, history: model.history, now: Date(),
          calendar: .current, model: model.sleepModel))
  }
}
