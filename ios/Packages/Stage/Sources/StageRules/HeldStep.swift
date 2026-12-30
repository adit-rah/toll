/// A held − or + goes at the pace of iPhone's own stepper: a step after half a second, then ten in a
/// second, and faster once it has gone on for a while.
public struct HeldStep: Sendable {
  private var last: (sign: String, at: Double)?

  public init() {}

  /// How long until the next step of one that has been held for so many seconds.
  public static func wait(after held: Double) -> Double {
    if held < StageNumbers.heldFirst { return StageNumbers.heldFirst }
    return held < StageNumbers.heldBeforeFaster ? StageNumbers.heldEach : StageNumbers.heldFaster
  }

  /// It moved a step by itself, held on this sign.
  public mutating func stepped(on sign: String, at seconds: Double) { last = (sign, seconds) }

  /// The number changes too often to fade: one would always be seen over the other.
  public var isHeld: Bool { last != nil }

  /// Whether a finger that lifts has tapped. At the end of a hold on this sign it hasn't, and nothing
  /// more moves.
  public mutating func isTap(on sign: String, at seconds: Double) -> Bool {
    if let last, last.sign == sign, seconds - last.at <= StageNumbers.heldGap { return false }
    last = nil
    return true
  }
}
