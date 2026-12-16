#if DEBUG
  import Foundation
  import TollCore

  /// States no scenario showed (#129, #141): a pause used past its regret time, Tonight with the
  /// wait running and its sheet swiped away, a held change to "Only when I'm home", the night locked
  /// with home not set, Your sleep after the free nights, Settings with Screen Time off and its
  /// activity log, and Dusk for someone coming back.
  extension DemoScenario {
    /// Locked like `home-blocked`, for the states built on it.
    var blockedToo: Bool {
      [.homePauseWaiting, .homeHeldHome, .homeBlockedAnywhere, .settingsTurnOffLocked].contains(
        self) || homeSky.map { [.night, .morning].contains($0.light) } == true
    }

    /// The activity log with a purchase the App Store didn't answer, as a tester would find it.
    func storeNotes(now: Date) -> [StoreNote] {
      guard self == .settingsLog else { return [] }
      return [StoreNote(at: now.addingTimeInterval(-60), problem: StoreProblem(stage: .lookup))]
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

    /// Settings' "Keep a copy of your nights" (D147): on, as by default, except where turned off.
    var keepsNights: Bool { self != .settingsKeepNightsOff }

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

  /// The prices as StoreKit would answer them, since the simulator has no App Store; any scenario
  /// named with `-no-price` after it opens as the app is before StoreKit answers (D34).
  extension DemoScenario {
    static let unpriced = "-no-price"

    /// The scenario's own name, without `-no-price`.
    static var named: String? {
      UserDefaults.standard.string(forKey: "TollDemo").map { name in
        // A scenario whose own name ends like a suffix is that scenario: `purchase-done` is the
        // purchase sheet's bought page, not the sheet with Done tapped (D161).
        if DemoScenario(rawValue: name) != nil { return name }
        var name = name
        for suffix in [
          unpriced, pulledSuffix, pullingSuffix, arrivingSuffix, doneSuffix, finishingSuffix,
        ]
        where name.hasSuffix(suffix) {
          name = String(name.dropLast(suffix.count))
        }
        return name
      }
    }

    /// Any scenario named with `-pulled` after it opens pulled 160 pt past the top, showing the
    /// space above the sky (D154); a still can't pull.
    static let pulledSuffix = "-pulled"
    static var pulled: Bool {
      UserDefaults.standard.string(forKey: "TollDemo")?.contains(pulledSuffix) == true
    }

    /// `-pulling`: the scroll is pulled past the top and let go, twice, as a finger would, for
    /// films where the runner can't drive the pull itself (D154).
    static let pullingSuffix = "-pulling"
    static var pulling: Bool {
      UserDefaults.standard.string(forKey: "TollDemo")?.contains(pullingSuffix) == true
    }

    /// `-done` after a setup scenario: its Done already tapped, so the first Tonight after Ready shows
    /// (D156). A tap on Done reaches the same, for a film.
    static let doneSuffix = "-done"
    static var done: Bool {
      guard let name = UserDefaults.standard.string(forKey: "TollDemo") else { return false }
      return name.hasSuffix(doneSuffix) && DemoScenario(rawValue: name) == nil
    }

    /// `-finishing`: Done is tapped in the app 20 s after the screen opens, once the runner is filming, for a film of Done going
    /// into Tonight when the runner can't tap (D156).
    static let finishingSuffix = "-finishing"
    static var finishing: Bool {
      UserDefaults.standard.string(forKey: "TollDemo")?.hasSuffix(finishingSuffix) == true
    }

    /// `-arriving`: last night's star on the row arrives again every few seconds, for films, since
    /// it arrives as the app opens, before the runner records (D155).
    static let arrivingSuffix = "-arriving"
    static var arriving: Bool {
      UserDefaults.standard.string(forKey: "TollDemo")?.contains(arrivingSuffix) == true
    }

    /// App Store Connect's prices for the two (D163), as StoreKit would give them.
    static var storePrices: StorePrices {
      UserDefaults.standard.string(forKey: "TollDemo")?.contains(unpriced) == true
        ? StorePrices()
        : StorePrices(legacy: "$24.99", monthly: "$4.99", period: .month)
    }
  }

  extension DemoFixture {
    /// The night is on and "Use anywhere" was chosen during it: the change waits for its end (B-3).
    mutating func polish(_ scenario: DemoScenario) {
      if scenario == .homeHeldHome, var night = state.sleepBlock {
        night.place = nil
        state.pending[night.id] = .save(night)
      }
      // Study switched off (#161): nothing of it is on, whatever its hours say.
      if [.blocksOff, .blockEditOff].contains(scenario),
        let study = state.blocks.firstIndex(where: { $0.id == BlockID("study") })
      {
        state.blocks[study].isOn = false
        state.runtime.active[BlockID("study")] = nil
      }
    }
  }
#endif
