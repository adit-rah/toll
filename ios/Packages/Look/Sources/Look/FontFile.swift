import Foundation

/// The one typeface, carried in this package with its license beside it.
public enum FontFile {
  public static let url = Bundle.module.url(
    forResource: "Figtree", withExtension: "ttf", subdirectory: "Fonts")
  public static let license = Bundle.module.url(
    forResource: "OFL", withExtension: "txt", subdirectory: "Fonts")
  /// iPhone draws the letters of a line of an exact height this far under its top, as a share of their
  /// size, however tall the line is. Measured in renders.
  private static let standsAt = 1.01

  /// How far to lift a line for its capitals to stand in the middle of it, as every gap counts on. Less
  /// than nothing lowers it.
  static func lift(size: Double, line: Double) -> Double {
    size * standsAt - (line + size * TypeStyle.capitals) / 2
  }

  /// How far a letter may reach past a line set tighter than that, as a share of its size.
  static let overhang = 0.35
}
