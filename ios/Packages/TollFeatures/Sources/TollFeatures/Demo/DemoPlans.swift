#if DEBUG
  import Foundation
  import TollCore

  /// D163's states: the free nights long over, with Monthly on, in Apple's billing grace, retrying,
  /// ended or unchecked, and with Legacy Edition beside it.
  extension DemoFixture {
    mutating func plans(_ scenario: DemoScenario, now: Date) {
      let day: TimeInterval = 86_400
      let calendar = Calendar.current
      let on = TollCore.Subscription(status: .active, until: now + 20 * day)
      let subscription: TollCore.Subscription
      switch scenario {
      case .homeBilling:
        subscription = TollCore.Subscription(status: .billingGrace, until: now + 5 * day)
      case .homeLapsed:
        subscription = TollCore.Subscription(
          status: .expired, until: now - 2 * day, renews: false, ended: now - 2 * day)
      case .homeBillingOff:
        subscription = TollCore.Subscription(status: .billingRetry, until: now - 3 * day)
      case .homeUnchecked:
        // Its date nine days ago, a week's grace since: Dusk couldn't check.
        subscription = TollCore.Subscription(
          status: .active, until: now - 9 * day, ended: now - 2 * day)
      case .settingsMonthly, .purchaseSubscriber, .purchaseDoneBeside, .settingsBoth:
        subscription = on
      default:
        return
      }
      // Set up forty days ago: the free nights ended a month ago.
      let start = calendar.date(byAdding: .day, value: -40, to: now) ?? now
      state.setupFinishedAt = start
      state.trial.start = start
      state.trial.ended = calendar.date(byAdding: .day, value: -33, to: now)
      state.trial.purchased = scenario == .settingsBoth
      state.trial.subscription = subscription
      state.trial.entitled = state.trial.paid(at: now, config: .defaults)
      if !state.trial.entitled { state.runtime.active = [:] }
    }
  }
#endif
