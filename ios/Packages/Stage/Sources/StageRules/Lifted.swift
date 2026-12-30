/// A row that a finger takes to another place, and where the others stand meanwhile. The list's own
/// order changes some time after the finger lets go. Everything is counted from the order there is, so
/// in the moment it changes nobody is seen to move.
public struct Lifted: Sendable, Equatable {
  public let id: String
  public let from: Int
  /// Where it would land if it were let go now.
  public var to: Int
  /// How far the finger has taken it, in points.
  public var by = 0.0
  public var isHeld = true

  public init(_ id: String, at place: Int) {
    self.id = id
    (from, to) = (place, place)
  }

  /// How many places the row at `index` is drawn from its own, where the lifted one is at `place`.
  public func away(_ index: Int, place: Int) -> Int {
    if index == place { return from - place }
    if index > place, index <= to { return -1 }
    return index < place && index >= to ? 1 : 0
  }
}
