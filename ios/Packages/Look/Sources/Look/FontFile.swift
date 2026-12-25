import Foundation

/// The one typeface, carried in this package with its license beside it.
public enum FontFile {
  public static let url = Bundle.module.url(
    forResource: "Figtree", withExtension: "ttf", subdirectory: "Fonts")
  public static let license = Bundle.module.url(
    forResource: "OFL", withExtension: "txt", subdirectory: "Fonts")
  /// About the height of a line the font sets by itself, as a share of its size.
  public static let naturalLine = 1.2
  /// How far a letter may reach past a line set tighter than that, as a share of its size.
  static let overhang = 0.35
}
