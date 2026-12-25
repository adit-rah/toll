/// How "Delete everything" ended, for a page to tell.
public enum Deletion: Sendable, Hashable, CaseIterable {
  /// Nothing is gone: the iPhone is too full to note what's to go.
  case notBegun
  case done
  /// Something is left, and it's tried again each time the app opens.
  case stillGoing
  /// Everything on this iPhone is gone. Friends is on another iPhone of theirs, to delete there.
  /// Otherwise its box goes by itself after 90 days without a visit.
  case heldElsewhere
  /// Everything on this iPhone is gone. There's a sign that Friends was on, and what opens its box isn't
  /// here: iCloud is late, or iCloud Keychain is off. A box goes by itself after 90 days without a visit.
  case couldntCheck
}
