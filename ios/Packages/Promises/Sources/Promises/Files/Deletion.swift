/// How "Delete everything" ended, for a page to tell.
public enum Deletion: Sendable, Hashable, CaseIterable {
  case done
  /// Something is left, and it's tried again each time the app opens.
  case stillGoing
  /// Everything on this iPhone is gone. Friends is on another iPhone of theirs, and is deleted there.
  /// Someone who no longer has that iPhone can close it from here, with a tap of its own.
  case heldElsewhere
  /// Everything on this iPhone is gone. Friends was on here, and what opens its box isn't: iCloud is
  /// late, or iCloud Keychain is off. A box goes by itself after 90 days without a visit.
  case couldntCheck
}
