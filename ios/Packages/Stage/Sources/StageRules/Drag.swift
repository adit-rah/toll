/// The drag down to lock. The phone follows the finger exactly.
public struct LockDrag: Sendable, Equatable {
  public let points: Double

  /// Only downwards. Pulling up moves nothing.
  public init(_ translation: Double) { points = max(0, translation) }

  public var pastTheLine: Bool { points > StageNumbers.dragToLock }
  /// Letting go here locks. Any earlier, it goes back.
  public var locks: Bool { pastTheLine }
}
