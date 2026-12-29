import Foundation

/// A finger on the picture. It opens Windows only if it stayed where it landed, all the way to the
/// lift: a scroll that begins slowly is still in place when the hold is up, so the lift decides.
public struct HeldPicture: Equatable, Sendable {
  private let x: Double
  private let y: Double
  private let landed: Date
  private var strayed = false

  public init(x: Double, y: Double, at landed: Date) {
    self.x = x
    self.y = y
    self.landed = landed
  }

  /// Whether this is still the same finger: one the system took away never says it lifted.
  public func began(x: Double, y: Double) -> Bool { self.x == x && self.y == y }

  public mutating func moved(x: Double, y: Double) {
    if (x * x + y * y).squareRoot() > StageNumbers.holdSlack { strayed = true }
  }

  public func opens(lifted: Date) -> Bool {
    !strayed && lifted.timeIntervalSince(landed) >= StageNumbers.holdPicture
  }
}
