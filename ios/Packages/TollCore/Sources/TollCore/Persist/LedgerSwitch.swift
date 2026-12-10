import Foundation

/// Whether Dusk keeps its copy of the nights in the Keychain (D147), the person's choice in
/// Settings, on until they turn it off. Kept in the Keychain beside the ledger, as the free nights'
/// start is: on this phone and in iCloud Keychain, so deleting Dusk can't turn it back on and
/// another phone on the same Apple ID follows it. Its text is `1` to keep, `0` not to; anything
/// else there reads as not keeping, so nothing is written without a plain yes.
public struct LedgerSwitch: Equatable, Sendable {
  /// One copy as the Keychain gave it.
  public enum Reading: Equatable, Sendable {
    case none
    /// The Keychain didn't say (locked, busy): nothing is kept, erased or brought back this pass.
    case unknown
    case text(String?)
  }

  public enum Choice: Equatable, Sendable {
    case keep, stop
    /// A copy didn't answer: do nothing with the ledger this time.
    case unknown
  }

  public static let keep = "1"
  public static let stop = "0"

  public var thisPhone: Reading
  public var appleID: Reading

  public init(thisPhone: Reading, appleID: Reading) {
    self.thisPhone = thisPhone
    self.appleID = appleID
  }

  /// The iCloud copy when there is one, as the Apple ID's latest choice; this phone's when iCloud
  /// has none (iCloud Keychain off, or its items removed); keeping when neither has one.
  public var choice: Choice {
    if thisPhone == .unknown || appleID == .unknown { return .unknown }
    if case .text(let text) = appleID { return Self.choice(text) }
    if case .text(let text) = thisPhone { return Self.choice(text) }
    return .keep
  }

  /// What to write so both copies agree: this phone's takes the iCloud choice, and a choice to stop
  /// made here goes back to iCloud if its copy is gone. A missing choice to keep is never written
  /// to iCloud, where it could replace another phone's choice to stop on its way here; nothing is
  /// written for the default.
  public var settled: (thisPhone: String?, appleID: String?) {
    guard choice != .unknown else { return (nil, nil) }
    let value = choice == .keep ? Self.keep : Self.stop
    switch (thisPhone, appleID) {
    case (.text(let here), .text):
      return (here == value ? nil : value, nil)
    case (.none, .text):
      return (value, nil)
    case (.text, .none):
      return (nil, choice == .stop ? Self.stop : nil)
    default:
      return (nil, nil)
    }
  }

  private static func choice(_ text: String?) -> Choice {
    text == keep ? .keep : .stop
  }
}
