import Foundation

extension Copy {
  /// How the person says they slept (D65, D128): one question on last night's card, answered in a
  /// tap or not at all. The answer is theirs, so its words may judge the night; Dusk's own lines
  /// never do.
  public enum Rating {
    public static let question = "How did you sleep?"
    /// Under the first and last bar: what the ends of the scale mean.
    public static let low = "Badly"
    public static let high = "Very well"
    /// Each level, for VoiceOver and the chosen answer's line.
    public static func name(_ level: Int, of levels: Int) -> String {
      let names = ["Badly", "Not well", "OK", "Well", "Very well"]
      guard levels == names.count, names.indices.contains(level - 1) else {
        return "\(level) of \(levels)"
      }
      return names[level - 1]
    }
    public static func spoken(_ level: Int, of levels: Int) -> String {
      "\(name(level, of: levels)), \(level) of \(levels)"
    }
    /// The question read out, with what is chosen.
    public static func spokenQuestion(chosen: Int?, of levels: Int) -> String {
      chosen.map { "\(question) \(name($0, of: levels))" } ?? question
    }
    public static let hint = "Saves how you slept last night"
  }
}
