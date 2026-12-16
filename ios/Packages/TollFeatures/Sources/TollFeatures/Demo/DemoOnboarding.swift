#if DEBUG
  import Foundation
  import TollCore

  /// Onboarding's scenarios (D68, #144, D153, D165): Dusk, new and coming back; the deal, fresh,
  /// used and with Buy now's other answers; and the steps after it.
  extension DemoScenario {
    /// The setup screens a scenario opens on, behind Dusk; nil past setup.
    var setupPath: [SetupModel.Step]? {
      let around: [SetupModel.Step] = [.fit, .sleep, .around]
      switch self {
      case .welcome, .welcomeRunning, .welcomeBought, .deal, .dealUsed, .dealBuyPending,
        .dealBuyUnanswered:
        return []
      case .fit: return [.fit]
      case .sleepFound, .sleepFoundWeekends, .sleepAsk, .sleepNone: return [.fit, .sleep]
      case .around, .aroundOff, .aroundBefore: return around
      case .screenTime, .screenTimeAllowed, .screenTimeDenied: return around + [.screenTime]
      case .blocklist: return around + [.screenTime, .blocklist]
      case .setupHome, .setupHomeOff: return around + [.screenTime, .blocklist, .home]
      case .ready, .readyHealth: return around + [.screenTime, .blocklist, .home, .ready]
      default: return nil
      }
    }

    /// The deal's Buy now that didn't go through, on the purchase sheet's page over the deal
    /// (D133, D165).
    var dealBuyPage: PurchasePage? {
      switch self {
      case .dealBuyPending: .pending
      case .dealBuyUnanswered: .unanswered
      default: nil
      }
    }

    /// Opens on the deal, as Dusk's button would (D165).
    var opensDeal: Bool { [.deal, .dealUsed, .dealBuyPending, .dealBuyUnanswered].contains(self) }

    /// A trial start kept in the Keychain (P-4), days before now: Dusk says Continue, and the deal
    /// says they're used (D165).
    var trialStartedDaysAgo: Int? {
      switch self {
      case .welcomeRunning: 3
      case .dealUsed: 30
      default: nil
      }
    }
  }
#endif
