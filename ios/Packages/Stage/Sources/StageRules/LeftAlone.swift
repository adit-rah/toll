import Look

/// How long nobody has done anything to a page. Time with something over it, such as iPhone's list of
/// contacts, doesn't count: the page under it went black, and whoever came back found that.
public struct LeftAlone: Sendable {
  private var since: Double

  public init(at now: Double) { since = now }

  /// How long until it's looked at again. Nil once it has been left alone for long enough. Whoever comes
  /// back from what was over it has all of the time again.
  public mutating func look(at now: Double, isCovered: Bool) -> Double? {
    if isCovered { since = now }
    let left = Metrics.HalfAsleep.fadeAfterSeconds - (now - since)
    return left > 0 ? min(left, StageNumbers.looksForCover) : nil
  }
}
