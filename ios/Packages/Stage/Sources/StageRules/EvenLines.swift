/// Words on a page break into lines of about one length, so the last is never one short word alone.
public enum EvenLines {
  /// The narrowest width, in whole points, at which the words are as tall as at the full one. `height`
  /// is how tall they are at a width. The full width for words on one line: they'd be the first to break
  /// if iPhone rounded the other way.
  public static func width(in full: Double, height: (Double) -> Double) -> Double {
    guard full.isFinite, full >= leastToTry else { return full }
    let tall = height(full)
    guard height(wide) < tall else { return full }
    // Words that take two lines or more fill over half of them, so no width under half can hold them.
    var tooNarrow = (full / 2).rounded(.down)
    guard height(tooNarrow) > tall else { return full }
    var holds = full
    while holds - tooNarrow > 1 {
      let tried = ((holds + tooNarrow) / 2).rounded(.down)
      if height(tried) > tall { tooNarrow = tried } else { holds = tried }
    }
    return holds
  }

  /// Layout also asks for the least room words can do with, which says nothing about their lines.
  private static let leastToTry = 100.0
  /// Every line that isn't broken on purpose is one line here.
  private static let wide = 10_000.0
}
