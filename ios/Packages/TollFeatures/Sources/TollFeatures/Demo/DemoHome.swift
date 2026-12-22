#if DEBUG
  import SwiftUI
  import TollCore
  import TollUI

  /// Home in one of its states, with the door or the purchase sheet over it where the scenario says.
  struct DemoHome: View {
    let app: AppModel
    let scenario: DemoScenario
    /// The purchase sheet from the pill, so a scripted tap on it opens what the app's does (D75).
    @State private var buying: Bool

    init(app: AppModel, scenario: DemoScenario) {
      self.app = app
      self.scenario = scenario
      _buying = State(initialValue: scenario == .homePillPurchase)
    }

    var body: some View {
      let now = DemoClock.now(for: scenario)
      let fixture = DemoFixture(scenario: scenario, now: now)
      let home = HomeSnapshot(
        state: fixture.state, log: fixture.log, now: now, calendar: .current,
        config: DemoScenario.config, screenTime: scenario != .homeScreenTimeOff,
        notifications: scenario.notifications ?? .allowed, history: fixture.history,
        readOnly: scenario == .homeReadOnly, flow: scenario.flow,
        headsUpTurnedOn: scenario.headsUpAnswered, model: scenario.sleepModel,
        dawn: DawnContext(oled: app.oled, turnedOn: scenario == .homeDawnOn),
        appsLost: scenario == .homeAppsLost ? [BlockID("sleep")] : [],
        notNowNote: scenario == .homeNotNow)
      DuskTabs(
        tab: .constant(scenario.tab),
        tonightPath: .constant(scenario.tab == .tonight ? scenario.routes : []),
        blocksPath: .constant(scenario.tab == .blocks ? scenario.routes : []), model: app,
        demoSleep: YourSleep(
          state: fixture.state, log: fixture.log, history: fixture.history, now: now,
          calendar: .current, model: scenario.sleepModel),
        openPurchase: {}
      ) {
        HomeView(
          home: home, prices: app.prices, locationFact: locationFact(app.location),
          openSettings: {}, openDoor: { _ in },
          openPurchase: { buying = true }, fixLocation: {}, asksAlways: app.asksAlways,
          snippet: scenario.snippet,
          lastNightStartsOpen: [
            .homeMorningOpen, .homeMorningLandmarkOpen, .homeMorningCardOpen,
            .homeMorningAsleepOpen, .homeMorningAskOpen, .homeMorningDawnStopped,
            .homeMorningMarked,
          ]
          .contains(scenario)
        )
        .sheet(isPresented: $buying) { PurchaseSheet(model: app, home: home) }
      }
      .environment(\.skyDemoFocus, scenario.skyFocus)
      .environment(\.sleepDemoScroll, DemoScenario.scrolled)
      // Health's ask shows as it would; in a demo it does nothing.
      .environment(\.askHealth, {})
      .sheet(isPresented: .constant(scenario.presentsSheet)) {
        switch scenario {
        case .purchase: PurchaseSheet(model: app, home: home)
        case .purchasePending: PurchaseSheet(model: app, home: home, outcome: .pending)
        case .purchaseFailed: PurchaseSheet(model: app, home: home, outcome: .failed)
        case .purchaseUnanswered: PurchaseSheet(model: app, home: home, outcome: .unanswered)
        case .purchaseUnconfirmed: PurchaseSheet(model: app, home: home, outcome: .unconfirmed)
        case .purchaseRestoreNone:
          PurchaseSheet(model: app, home: home, outcome: .nothingToRestore)
        case .purchaseDone: PurchaseSheet(model: app, home: home, outcome: .purchased)
        case .purchaseLegacy: PurchaseSheet(model: app, home: home, selected: .legacy)
        case .purchaseSubscriber: PurchaseSheet(model: app, home: home)
        case .purchaseDoneBeside:
          PurchaseSheet(model: app, home: home, outcome: .purchased, boughtBesideMonthly: true)
        case .purchaseRestoreUnanswered:
          PurchaseSheet(model: app, home: home, outcome: .restoreUnanswered)
        case .settingsRestoreUnanswered:
          RestoreSheet(outcome: .unanswered, restore: { .unanswered })
        case .settingsHowItWorks: HowItWorks(config: app.config)
        case .settingsSleepHelp: HelpSheet.sleepHelp
        case .settingsStaysOpen: StaysOpenSheet(open: StaysOpen(state: app.state))
        case .settingsTurnOff: TurnOffSheet(model: app) {}
        case .settingsTurnOffSkips: TurnOffSheet(model: app, length: .week) {}
        case .timingSheet: TimingOfferSheet(app: app) {}
        case .homeAwake: HelpersSheet(model: app, inBed: true) {}
        case _ where scenario.dawnSheet:
          if let night = home.startDawn {
            DawnStartSheet(model: app, night: night, start: {}, cancel: {}, now: { now })
          }
        case _ where scenario.setHomePath != nil:
          DemoSetHome(app: app, path: scenario.setHomePath ?? [])
        case _ where scenario.fitSheetPath != nil:
          FitFlowSheet(app: app, path: scenario.fitSheetPath ?? []) {}
        case _ where scenario.helperSheet:
          HelpersSheet(
            model: app, page: scenario.helperPage,
            demoUntil: [.beforeBedBreathe, .beforeBedBreatheSilent].contains(scenario)
              ? now.addingTimeInterval(150) : nil
          ) {}
        default:
          TimelineView(.periodic(from: .now, by: 1)) { tick in DoorSheet(model: app, now: tick.date)
          }
        }
      }
    }
  }
#endif
