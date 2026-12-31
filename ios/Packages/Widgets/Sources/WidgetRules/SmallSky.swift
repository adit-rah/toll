/// The room in the small widget's sky, where the words and the light stand side by side. Times are of
/// different widths, so the words are kept this far from the light whatever they read, and a wide one
/// is set a little smaller.
public enum SmallSky {
  /// From the widget's edge to the words, and from the light to the other edge.
  public static let edge = 18.0
  /// The least there is between the words and the light.
  public static let clearOfLight = 10.0
  /// Words are never set smaller than this share of their size.
  public static let leastScale = 0.85
  /// Narrower than this, the widest time beside the light would have to be set smaller than that.
  /// Then the words have the whole width, and the light goes below them.
  public static let leastRoom = 95.0

  /// How wide the words may be beside a light whose left side is here. Nil when that's too little.
  public static func room(lightLeft: Double) -> Double? {
    let room = lightLeft - edge - clearOfLight
    return room >= leastRoom ? room : nil
  }
}
