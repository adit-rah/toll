import Foundation

/// The little a window moves as the phone is tilted. However the phone is held counts as still: the
/// hold it's measured from follows the phone, so the picture settles back.
public struct Tilt: Sendable, Equatable {
  public static var readsPerSecond: Double { Tuning.tiltReadsPerSecond }

  /// Across the screen, from -1 to 1.
  public private(set) var lean = 0.0
  private var held: Double?
  private var eased = 0.0

  public init() {}

  /// `gravity` is how far gravity points across the screen, from -1 to 1, `seconds` after the last.
  public mutating func read(gravity: Double, after seconds: Double) {
    guard let from = held else {
      held = gravity
      return
    }
    let share = 1 - exp(-max(0, seconds) / Tuning.tiltSettle)
    let now = from + (gravity - from) * share
    held = now
    let wanted = ((gravity - now) / Tuning.fullTilt).clamped(-1, 1)
    eased += (wanted - eased) * (1 - exp(-max(0, seconds) / Tuning.tiltSoftens))
    // A hand is never quite still, and what nobody can see isn't drawn again.
    if abs(eased - lean) >= Tuning.tiltStep { lean = eased }
  }

  /// The points each depth slides at a full tilt. The light stays where the hour has it.
  public static var far: Double { Tuning.tiltFar }
  public static var near: Double { Tuning.tiltNear }
  public static func cloud(_ cloud: Cloud) -> Double {
    Tuning.tiltClouds.far + (Tuning.tiltClouds.near - Tuning.tiltClouds.far) * cloud.near
  }
}
