/// A held − or + goes at the pace of iPhone's own stepper: a step after half a second, then ten in a
/// second, and faster once it has gone on for a while.
public struct HeldStep: Sendable {
  private var last: Double?

  public init() {}

  /// How long until the next step of one that has been held for so many seconds.
  public static func wait(after held: Double) -> Double {
    if held < StageNumbers.heldFirst { return StageNumbers.heldFirst }
    return held < StageNumbers.heldBeforeFaster ? StageNumbers.heldEach : StageNumbers.heldFaster
  }

  /// It moved a step by itself.
  public mutating func stepped(at seconds: Double) { last = seconds }

  /// Whether a finger that lifts has tapped. At the end of a hold it hasn't, and nothing more moves.
  public func isTap(at seconds: Double) -> Bool {
    last.map { seconds - $0 > StageNumbers.heldGap } ?? true
  }
}
