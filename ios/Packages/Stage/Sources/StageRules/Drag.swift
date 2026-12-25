/// The drag down to lock. The phone follows the finger exactly.
public struct LockDrag: Sendable, Equatable {
  public let points: Double

  /// Only a pull that's clearly downwards. Up, or more across than down, moves nothing.
  public init(_ down: Double, across: Double = 0) {
    points = down > abs(across) * 2 ? down : 0
  }

  public var pastTheLine: Bool { points > StageNumbers.dragToLock }
  /// Letting go here locks. Any earlier, it goes back.
  public var locks: Bool { pastTheLine }
}
