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

  /// Off erases the copy from this phone's Keychain and from iCloud Keychain at once; on starts a
  /// fresh copy from this phone's night log at the recording that runs now.
  func keepNights(_ keep: Bool) {
    keepsNights = keep
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    // Here, before the recording reads the switch: a few small Keychain items, as the free nights'
    // start is read and written at every opening.
    NightLedgerStore().keep(keep, now: Date(), calendar: .current, config: config)
    keepsNights = NightLedgerStore().keeping
    // Kept: the fresh copy. Not: a recording already under way may have written after the erase,
    // and this one, queued behind it, erases again.
    recordNights()
  }
}
