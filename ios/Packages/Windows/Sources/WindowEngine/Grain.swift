import Foundation

/// The speckle of a paper print: one small square of grays, repeated. It keeps the dark skies from
/// showing bands.
public enum Grain {
  public static let side = 110
  public static let grays: [UInt8] = {
    var dice = Dice(7)
    return (0..<side * side).map { _ in
      let wide = sqrt(-2 * log(max(dice.roll(), 1e-9))) * cos(2 * .pi * dice.roll())
      return UInt8((128 + 46 * wide).clamped(0, 255))
    }
  }()
}
