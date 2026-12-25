/// The person's text size, as iPhone's steps.
public enum TextSize: Int, Sendable, Comparable, CaseIterable {
  case xSmall, small, medium, large, xLarge, xxLarge, xxxLarge
  case accessibility1, accessibility2, accessibility3, accessibility4, accessibility5

  public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

  /// How much bigger body words are than at the usual size.
  public var scale: Double {
    [0.82, 0.88, 0.94, 1, 1.12, 1.24, 1.35, 1.65, 1.94, 2.35, 2.76, 3.12][rawValue]
  }

  public var isAccessibility: Bool { self >= .accessibility1 }
  /// At the largest sizes the picture goes, and every word stays.
  public var dropsPicture: Bool { self >= .accessibility3 }
}
