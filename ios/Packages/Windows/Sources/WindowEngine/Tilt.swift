import Foundation

/// The little a window moves as the phone is tilted. However the phone is held counts as still: the
/// hold it's measured from follows the phone, so the picture settles back.
public struct Tilt: Sendable, Equatable {
  public static var readsPerSecond: Double { Tuning.tiltReadsPerSecond }

  /// Across the screen, from -1 to 1.
  public private(set) var lean = 0.0
  private var held: Double?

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
    lean = ((gravity - now) / Tuning.fullTilt).clamped(-1, 1)
  }

  /// Points each depth slides.
  public var light: Double { lean * Tuning.tiltLight }
  public var far: Double { lean * Tuning.tiltFar }
}
