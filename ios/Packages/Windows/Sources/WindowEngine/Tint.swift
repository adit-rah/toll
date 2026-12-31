import Foundation

/// A color as plain numbers, 0 to 1. Turning it into a screen color is the drawing target's work.
public struct Tint: Hashable, Sendable {
  public var red: Double
  public var green: Double
  public var blue: Double

  public init(red: Double, green: Double, blue: Double) {
    self.red = red
    self.green = green
    self.blue = blue
  }

  /// "#rrggbb". Anything else is black, which a test of the window files would show.
  public init(_ hex: String) {
    let value = UInt32(hex.dropFirst(), radix: 16) ?? 0
    self.init(
      red: Double((value >> 16) & 255) / 255, green: Double((value >> 8) & 255) / 255,
      blue: Double(value & 255) / 255)
  }

  public static let white = Tint("#ffffff")
  public static let black = Tint("#000000")

  public func mixed(_ other: Tint, _ amount: Double) -> Tint {
    let t = amount.clamped()
    return Tint(
      red: red + (other.red - red) * t, green: green + (other.green - green) * t,
      blue: blue + (other.blue - blue) * t)
  }

  var luminance: Double {
    func linear(_ c: Double) -> Double {
      c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
  }

  public func contrast(with other: Tint) -> Double {
    let (a, b) = (luminance, other.luminance)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)
  }

  static func weighted(_ parts: [(Tint, Double)]) -> Tint {
    var out = Tint(red: 0, green: 0, blue: 0)
    for (tint, weight) in parts {
      out.red += tint.red * weight
      out.green += tint.green * weight
      out.blue += tint.blue * weight
    }
    return out
  }
}

extension Double {
  func clamped(_ low: Double = 0, _ high: Double = 1) -> Double { min(max(self, low), high) }

  /// 0 before `from`, 1 after `to`, easing between. `from` may be the larger, to count down.
  func ramp(from: Double, to: Double) -> Double {
    let t = ((self - from) / (to - from)).clamped()
    return t * t * (3 - 2 * t)
  }

  /// The same, and all of it at once where there's no way to go.
  func share(from: Double, to: Double) -> Double { to > from ? ramp(from: from, to: to) : 1 }

  /// Wrapped into 0 up to `size`, also for negative numbers.
  func wrapped(_ size: Double) -> Double {
    let r = truncatingRemainder(dividingBy: size)
    return r < 0 ? r + size : r
  }
}
