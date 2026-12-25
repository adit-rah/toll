import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D147: the person's switch for the ledger, kept in the Keychain on this phone and in iCloud, so
/// deleting Dusk can't turn it back on and a phone on the same Apple ID follows it.
struct LedgerSwitchTests {
  typealias S = LedgerSwitch

  func writes(_ reading: S) -> [String?] {
    let settled = reading.settled
    return [settled.thisPhone, settled.appleID, settled.confirms ? "confirms" : nil]
  }

  @Test func onUntilTurnedOff() {
    #expect(S(thisPhone: .none, appleID: .none).choice == .keep)
    #expect(S(thisPhone: .text("1"), appleID: .none).choice == .keep)
    #expect(S(thisPhone: .text("0"), appleID: .none).choice == .stop)
    // Nothing is written for the default: an iCloud "off" on its way here must not be replaced.
    #expect(writes(S(thisPhone: .none, appleID: .none)) == [nil, nil, nil])
    #expect(writes(S(thisPhone: .text("1"), appleID: .none)) == [nil, nil, nil])
  }

  @Test func iCloudsChoiceLeadsAndThisPhoneFollows() {
    let off = S(thisPhone: .text("1"), appleID: .text("0"))
    #expect(off.choice == .stop)
    #expect(writes(off) == ["0", nil, nil])
    let on = S(thisPhone: .text("0"), appleID: .text("1"))
    #expect(on.choice == .keep)
    #expect(writes(on) == ["1", nil, nil])
    #expect(writes(S(thisPhone: .none, appleID: .text("0"))) == ["0", nil, nil])
    #expect(writes(S(thisPhone: .text("0"), appleID: .text("0"))) == [nil, nil, nil])
  }

  /// iCloud Keychain's items removed, or iCloud Keychain off: this phone's "off" still holds, and
  /// goes back to iCloud.
  @Test func thisPhonesOffOutlastsICloud() {
    let reading = S(thisPhone: .text("0"), appleID: .none)
    #expect(reading.choice == .stop)
    #expect(writes(reading) == [nil, "0", nil])
  }

  /// Turned off here, and iCloud's write failed: this phone's choice leads until iCloud has it,
  /// so the switch doesn't flip back on; the next pass writes iCloud again, then clears the mark.
  @Test func aChoiceMadeHereLeadsUntilICloudHasIt() {
    #expect(S.chosen(false) == "0+")
    #expect(S.chosen(true) == "1+")
    let failed = S(thisPhone: .text(S.chosen(false)), appleID: .text("1"))
    #expect(failed.choice == .stop)
    #expect(writes(failed) == ["0", "0", "confirms"])
    let gone = S(thisPhone: .text(S.chosen(false)), appleID: .none)
    #expect(gone.choice == .stop)
    #expect(writes(gone) == ["0", "0", "confirms"])
    // iCloud already took it: only the mark goes.
    #expect(writes(S(thisPhone: .text("0+"), appleID: .text("0"))) == ["0", nil, "confirms"])
    // Turned on here after iCloud's "off": on here, and never a "0" back to iCloud.
    let on = S(
      thisPhone: .text(S.chosen(true)), appleID: .text("0"), thisPhoneWritten: later,
      appleIDWritten: earlier)
    #expect(on.choice == .keep)
    #expect(writes(on) == ["1", "1", "confirms"])
  }

  let earlier = Date(timeIntervalSinceReferenceDate: 800_000_000)
  let later = Date(timeIntervalSinceReferenceDate: 800_000_600)

  /// D147's re-review: a mark left over from an "on" here never beats another phone's later "off":
  /// iCloud's newer choice leads and the mark is cleared.
  @Test func onNeverBeatsALaterOff() {
    let stale = S(
      thisPhone: .text(S.chosen(true)), appleID: .text("0"), thisPhoneWritten: earlier,
      appleIDWritten: later)
    #expect(stale.choice == .stop)
    #expect(stale.action == .erase)
    #expect(writes(stale) == ["0", nil, nil])
    // Times not known: only a marked "off" leads.
    #expect(S(thisPhone: .text(S.chosen(true)), appleID: .text("0")).choice == .stop)
    #expect(S(thisPhone: .text(S.chosen(false)), appleID: .text("1")).choice == .stop)
    // A later "on" from another phone wins over an older "off" marked here, as the latest choice.
    let newerOn = S(
      thisPhone: .text(S.chosen(false)), appleID: .text("1"), thisPhoneWritten: earlier,
      appleIDWritten: later)
    #expect(newerOn.choice == .keep)
    #expect(writes(newerOn) == ["1", nil, nil])
    // Written the same moment: the mark, this phone's own choice, leads.
    let same = S(
      thisPhone: .text(S.chosen(false)), appleID: .text("1"), thisPhoneWritten: earlier,
      appleIDWritten: earlier)
    #expect(same.choice == .stop)
  }

  /// D147's re-review: a copy that didn't answer stops the pass, and erases nothing.
  @Test func anUnansweredReadNeverErases() {
    #expect(S(thisPhone: .unknown, appleID: .text("0")).action == .wait)
    #expect(S(thisPhone: .text("0"), appleID: .unknown).action == .wait)
    #expect(S(thisPhone: .unknown, appleID: .unknown).action == .wait)
    #expect(S(thisPhone: .text("0"), appleID: .text("0")).action == .erase)
    #expect(S(thisPhone: .none, appleID: .none).action == .write)
  }

  @Test func anythingButAPlainYesIsOffAndAnUnknownCopyIsNothing() {
    #expect(S(thisPhone: .none, appleID: .text("yes")).choice == .stop)
    #expect(S(thisPhone: .none, appleID: .text(nil)).choice == .stop)
    #expect(S(thisPhone: .text("1++"), appleID: .none).choice == .stop)
    let busy = S(thisPhone: .unknown, appleID: .text("0"))
    #expect(busy.choice == .unknown)
    #expect(writes(busy) == [nil, nil, nil])
    #expect(S(thisPhone: .text("0+"), appleID: .unknown).choice == .unknown)
  }

  /// What a recording checks before each write (`NightLedgerStore`): only a plain keep writes, so
  /// a write after another phone's "off" arrives, or mid-change here, erases instead.
  @Test func onlyKeepWrites() {
    let midChange = S(thisPhone: .text(S.chosen(false)), appleID: .text("1"))
    #expect(midChange.choice != .keep)
    #expect(S(thisPhone: .text("1"), appleID: .text("0")).choice != .keep)
    #expect(S(thisPhone: .unknown, appleID: .text("1")).choice != .keep)
  }
}
