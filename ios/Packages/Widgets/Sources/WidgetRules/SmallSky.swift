/// The room in a low widget's sky, where the time and the light stand side by side. How high the
/// light stands says how near the lock is, so it goes below the words only for a time that can't
/// stand beside it, and never touches them.
public enum SmallSky {
  /// From the widget's edge to the words, and from the small one's light to the other edge.
  public static let edge = 18.0
  /// The least there is between the words and the light.
  public static let clearOfLight = 10.0
  /// Words are never set smaller than this share of their size.
  public static let leastScale = 0.85

  /// How wide the words may be beside a light whose left side is here, when the time is this wide
  /// at its full size. Nil when the time would have to be set too small: then the words have the
  /// whole width, and the light goes below them.
  public static func room(lightLeft: Double, time: Double) -> Double? {
    let room = lightLeft - edge - clearOfLight
    return time * leastScale <= room ? room : nil
  }

  /// How wide a large time is at its full size: its numbers, and what they count at half of it. The
  /// widths are the app's font's, in thousandths of the size.
  public static func width(of time: String, size: Double = 34) -> Double {
    time.split { $0 == " " || $0 == "\u{a0}" }.enumerated().reduce(0) { all, part in
      let counts = ["am", "pm", "h", "min"].contains(part.element)
      let drawn = counts ? size / 2 : size
      let tracking = counts ? 0 : -22.0
      let letters = part.element.reduce(0) { $0 + (advances[$1] ?? 620) + tracking }
      // What counts stands a little after its number.
      let before = part.offset == 0 ? 0 : size * 0.07
      return all + before + letters * drawn / 1000
    }
  }

  private static let advances: [Character: Double] = [
    "0": 643, "1": 416, "2": 564, "3": 547, "4": 624, "5": 576, "6": 569, "7": 542, "8": 614,
    "9": 569, ":": 266, "a": 516, "m": 857, "p": 594, "h": 561, "i": 240, "n": 561,
  ]
}
