import Testing

@testable import TollCore

/// D147: the person's switch for the ledger, kept in the Keychain on this phone and in iCloud, so
/// deleting Dusk can't turn it back on and a phone on the same Apple ID follows it.
struct LedgerSwitchTests {
  typealias S = LedgerSwitch

  @Test func onUntilTurnedOff() {
    #expect(S(thisPhone: .none, appleID: .none).choice == .keep)
    #expect(S(thisPhone: .text("1"), appleID: .none).choice == .keep)
    #expect(S(thisPhone: .text("0"), appleID: .none).choice == .stop)
    // Nothing is written for the default: an iCloud "off" on its way here must not be replaced.
    #expect(S(thisPhone: .none, appleID: .none).settled == (nil, nil))
    #expect(S(thisPhone: .text("1"), appleID: .none).settled == (nil, nil))
  }

  @Test func iCloudsChoiceLeadsAndThisPhoneFollows() {
    let off = S(thisPhone: .text("1"), appleID: .text("0"))
    #expect(off.choice == .stop)
    #expect(off.settled == ("0", nil))
    let on = S(thisPhone: .text("0"), appleID: .text("1"))
    #expect(on.choice == .keep)
    #expect(on.settled == ("1", nil))
    #expect(S(thisPhone: .none, appleID: .text("0")).settled == ("0", nil))
    #expect(S(thisPhone: .text("0"), appleID: .text("0")).settled == (nil, nil))
  }

  /// iCloud Keychain's items removed, or iCloud Keychain off: this phone's "off" still holds, and
  /// goes back to iCloud.
  @Test func thisPhonesOffOutlastsICloud() {
    let reading = S(thisPhone: .text("0"), appleID: .none)
    #expect(reading.choice == .stop)
    #expect(reading.settled == (nil, "0"))
  }

  @Test func anythingButAPlainYesIsOffAndAnUnknownCopyIsNothing() {
    #expect(S(thisPhone: .none, appleID: .text("yes")).choice == .stop)
    #expect(S(thisPhone: .none, appleID: .text(nil)).choice == .stop)
    let busy = S(thisPhone: .unknown, appleID: .text("0"))
    #expect(busy.choice == .unknown)
    #expect(busy.settled == (nil, nil))
    #expect(S(thisPhone: .text("0"), appleID: .unknown).choice == .unknown)
  }
}
