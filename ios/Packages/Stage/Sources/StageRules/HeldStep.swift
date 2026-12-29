/// A held − or + goes faster the longer it's held. Presses closer together than a finger can tap are
/// one hold.
public struct HeldStep: Sendable {
  private var last: Double?
  private var run = 0

  public init() {}

  /// How many steps this press moves.
  public mutating func next(at seconds: Double) -> Int {
    let isHeld = last.map { seconds - $0 < StageNumbers.heldGap } ?? false
    (last, run) = (seconds, isHeld ? run + 1 : 0)
    if run < StageNumbers.heldBeforeFaster { return 1 }
    return run < StageNumbers.heldBeforeFastest ? 3 : 6
  }
}
