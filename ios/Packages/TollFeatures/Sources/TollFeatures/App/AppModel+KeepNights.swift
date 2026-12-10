import Foundation
import TollCore
import TollData

/// Settings' switch for Dusk's copy of the nights in the Keychain (D147). The rules are TollCore's
/// `LedgerSwitch` and `NightLedger`; `NightLedgerStore` reads and writes.
extension AppModel {
  func readKeeping() {
    #if DEBUG
      // A demo shows its own answer; the simulator's Keychain isn't the person's.
      if let demo = DemoScenario.current {
        keepsNights = demo.keepsNights
        return
      }
    #endif
    keepsNights = NightLedgerStore().keeping
  }

  /// Off erases the copy from this phone's Keychain and from iCloud Keychain; on starts a fresh
  /// copy from this phone's night log at the recording that follows. Off the main actor: a
  /// recording may hold the store's lock for a whole pass, and the switch waits for it.
  func keepNights(_ keep: Bool) {
    keepsNights = keep
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    let config = config
    Task { [weak self] in
      let keeping = await Task.detached(priority: .userInitiated) {
        NightLedgerStore().keep(keep, now: Date(), calendar: .current, config: config)
        return NightLedgerStore().keeping
      }.value
      guard let self else { return }
      keepsNights = keeping
      // Kept: the fresh copy. Not: a recording that was under way may have written before the
      // erase took the lock; this one, after it, erases again.
      recordNights()
    }
  }
}
