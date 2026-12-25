/// What the Keychain answered.
public enum KeychainLook: Sendable, Equatable {
  case nothing
  case found(String)
  /// It's locked or busy, which says nothing about whether the item is there.
  case shut
}

/// How the app knows it's still on the same iPhone. A random word sits in the Keychain in a way iPhone
/// never moves to another phone, and every file about a running lock carries a copy. After a restore
/// onto another iPhone the files are there and the word isn't.
public struct PhoneMark: Sendable {
  private let look: @Sendable () -> KeychainLook
  private let keep: @Sendable (String) -> Bool

  /// `keep` only adds: when an item is there already it leaves it and answers false.
  public init(
    look: @escaping @Sendable () -> KeychainLook, keep: @escaping @Sendable (String) -> Bool
  ) {
    self.look = look
    self.keep = keep
  }

  /// This phone's word. A phone without one gets `new`. Nil when the Keychain doesn't answer: then
  /// nobody knows, and nothing may be forgotten.
  public func current(new: @autoclosure () -> String) -> String? {
    switch look() {
    case .found(let mark): return mark
    case .shut: return nil
    case .nothing:
      let mark = new()
      if keep(mark) { return mark }
      // Another program was first.
      if case .found(let theirs) = look() { return theirs }
      return nil
    }
  }

  /// Only two words that are both known and differ say so.
  public static func isAnotherPhone(written: String?, now: String?) -> Bool {
    guard let written, let now else { return false }
    return written != now
  }
}

/// Whether the earlier app's files came here from another iPhone, where the chosen apps mean nothing.
/// It wrote no word, but finishing setup left an item in this phone's Keychain that never moves, and
/// only a phone it ran on has its timers or holds apps shut.
///
/// All three can be gone on the phone it always ran on. So this only ever decides whether to ask for the
/// apps again. Everything else comes over either way.
public enum EarlierPhone {
  public static func needsAppsAgain(setUpHere: KeychainLook, hasTimers: Bool, holdsAppsShut: Bool)
    -> Bool
  {
    setUpHere == .nothing && !hasTimers && !holdsAppsShut
  }
}
