import Foundation

/// A color as plain numbers, so its contrast can be checked anywhere.
public struct RGB: Sendable, Hashable {
  public let red: Double
  public let green: Double
  public let blue: Double
  public let alpha: Double

  public init(_ hex: UInt32, alpha: Double = 1) {
    red = Double((hex >> 16) & 0xff) / 255
    green = Double((hex >> 8) & 0xff) / 255
    blue = Double(hex & 0xff) / 255
    self.alpha = alpha
  }

  private init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
    (self.red, self.green, self.blue, self.alpha) = (red, green, blue, alpha)
  }

  public func opacity(_ alpha: Double) -> RGB {
    RGB(red: red, green: green, blue: blue, alpha: alpha)
  }

  /// What shows when this is drawn over `back`.
  public func over(_ back: RGB) -> RGB {
    RGB(
      red: red * alpha + back.red * (1 - alpha), green: green * alpha + back.green * (1 - alpha),
      blue: blue * alpha + back.blue * (1 - alpha))
  }

  /// `share` of the way from this to the other.
  public func mixed(_ other: RGB, _ share: Double) -> RGB {
    func part(_ a: Double, _ b: Double) -> Double { a + (b - a) * share }
    return RGB(
      red: part(red, other.red), green: part(green, other.green), blue: part(blue, other.blue),
      alpha: part(alpha, other.alpha))
  }

  /// The same to the eye: a mix of two is only ever as near as its rounding.
  func isAbout(_ other: RGB) -> Bool {
    [red - other.red, green - other.green, blue - other.blue].allSatisfy { abs($0) < 0.012 }
  }

  private var luminance: Double {
    func linear(_ c: Double) -> Double {
      c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
  }

  /// The WCAG contrast of this drawn on `back`, from 1 to 21.
  public func contrast(on back: RGB) -> Double {
    let (a, b) = (over(back).luminance, back.luminance)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)
  }
}

/// The least contrast each kind of thing needs.
public enum Contrast {
  public static let words = 4.5
  /// A little more for second words, which stand on several things.
  static let quietest = 4.6
  /// Outlines and chart marks.
  public static let shapes = 3.0
}
