import Foundation

/// Whether Dusk keeps its copy of the nights in the Keychain (D147), the person's choice in
/// Settings, on until they turn it off. Kept in the Keychain beside the ledger, as the free nights'
/// start is: on this phone and in iCloud Keychain, so deleting Dusk can't turn it back on and
/// another phone on the same Apple ID follows it.
///
/// Its text is `1` to keep, `0` not to. This phone's copy is written first, marked `+` (`1+`, `0+`)
/// until iCloud's copy has the same choice: while marked, this phone's choice leads here, so an
/// iCloud write that failed can't turn the switch back by itself; the next pass writes iCloud
/// again. Anything else there reads as not keeping, so nothing is written without a plain yes.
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
  static let pendingMark = "+"

  public var thisPhone: Reading
  public var appleID: Reading

  public init(thisPhone: Reading, appleID: Reading) {
    self.thisPhone = thisPhone
    self.appleID = appleID
  }

  /// This phone's choice while iCloud doesn't have it yet; else iCloud's, as the Apple ID's latest
  /// choice; else this phone's (iCloud Keychain off, or its items removed); keeping when neither
  /// has one.
  public var choice: Choice {
    if thisPhone == .unknown || appleID == .unknown { return .unknown }
    if case .text(let text) = thisPhone, Self.pending(text) { return Self.choice(text) }
    if case .text(let text) = appleID { return Self.choice(text) }
    if case .text(let text) = thisPhone { return Self.choice(text) }
    return .keep
  }

  /// What to write so both copies agree. `appleID` first; `thisPhone` only after it, and, when
  /// this phone's choice was waiting for iCloud (`confirms`), only once iCloud's write succeeded.
  /// A missing choice to keep is never written to iCloud, where it could replace another phone's
  /// choice to stop on its way here; nothing is written for the default.
  public var settled: (thisPhone: String?, appleID: String?, confirms: Bool) {
    guard choice != .unknown else { return (nil, nil, false) }
    let value = choice == .keep ? Self.keep : Self.stop
    switch (thisPhone, appleID) {
    case (.text(let here), .text(let cloud)) where Self.pending(here):
      return (value, cloud == value ? nil : value, true)
    case (.text(let here), .none) where Self.pending(here):
      return (value, value, true)
    case (.text(let here), .text):
      return (here == value ? nil : value, nil, false)
    case (.none, .text):
      return (value, nil, false)
    case (.text, .none):
      return (nil, choice == .stop ? Self.stop : nil, false)
    default:
      return (nil, nil, false)
    }
  }

  /// This phone's copy when the person chooses here: marked until iCloud has it.
  public static func chosen(_ keep: Bool) -> String {
    (keep ? Self.keep : Self.stop) + pendingMark
  }

  private static func pending(_ text: String?) -> Bool {
    text?.hasSuffix(pendingMark) == true
  }

  private static func choice(_ text: String?) -> Choice {
    let value = pending(text) ? text.map { String($0.dropLast()) } : text
    return value == keep ? .keep : .stop
  }
}
