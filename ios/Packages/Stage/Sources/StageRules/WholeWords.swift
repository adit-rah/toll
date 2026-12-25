import Foundation
import Promises

/// No word, number or time is broken in two. Numbers and times are held together, and a word too
/// wide for its place is drawn smaller, it alone, until it fits.
public enum WholeWords {
  private static let held: Character = "\u{a0}"

  /// The words with the spaces inside a time or a long number made unbreakable.
  public static func held(_ words: String) -> String {
    var letters = Array(words)
    for index in letters.indices.dropFirst().dropLast() where letters[index] == " " {
      let (before, after) = (letters[index - 1], letters[index + 1])
      guard before.isNumber || before == ")" else { continue }
      let rest = letters[(index + 1)...].prefix { $0.isLetter }
      if after.isNumber || after == "(" || ["am", "pm"].contains(String(rest)) {
        letters[index] = held
      }
    }
    return String(letters)
  }

  /// Each piece that stays on one line, one to a line.
  public static func pieces(_ words: String) -> String {
    words.split { $0 == " " || $0 == "\n" }.joined(separator: "\n")
  }

  public static func longest(_ words: String) -> Int {
    words.split { $0 == " " || $0 == "\n" }.map(\.count).max() ?? 0
  }

  /// Whether a phrase has to be measured before it's drawn. Short words and a time fit anywhere at
  /// the usual sizes, where only a long number may not.
  public static func mayNotFit(_ words: String, _ text: TextSize) -> Bool {
    let kept = held(words)
    if text.isAccessibility { return longest(kept) >= StageNumbers.longWord }
    return kept != words && longest(kept) >= StageNumbers.longNumber
  }

  /// The sizes of words to try, the person's own first. Only the largest sizes come down, and never
  /// under the least one.
  public static func sizes(_ text: TextSize) -> [TextSize] {
    guard text.isAccessibility else { return [text] }
    return TextSize.allCases.filter {
      $0.scale <= text.scale && $0.scale >= StageNumbers.leastForALongWord.scale
    }.sorted { $0.scale > $1.scale }
  }

  /// The first way of drawing whose widest piece fits, or the last if none does.
  public static func first(widest: [Double], in width: Double) -> Int {
    widest.firstIndex { $0 <= width + 0.5 } ?? max(0, widest.count - 1)
  }
}
