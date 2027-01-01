import Foundation
import Pages
import Promises
import Words

/// No word, number or time is broken in two. Numbers and times are held together, and a word too
/// wide for its place is drawn smaller, it alone, until it fits.
public enum WholeWords {
  private static let held: Character = "\u{a0}"

  /// Takes no room, and no line ends at it.
  private static let joined = "\u{2060}"

  /// The words with the spaces inside a time or a long number made unbreakable. Among the largest,
  /// where a line holds a word or two, one with a hyphen is held whole as well.
  public static func held(_ words: String, _ text: TextSize = .large) -> String {
    var letters = Array(words)
    for index in letters.indices.dropFirst().dropLast() where letters[index] == " " {
      let (before, after) = (letters[index - 1], letters[index + 1])
      guard before.isNumber || before == ")" else { continue }
      let rest = letters[(index + 1)...].prefix { $0.isLetter }
      if after.isNumber || after == "(" || ["am", "pm"].contains(String(rest)) {
        letters[index] = held
      }
    }
    guard text.isAccessibility else { return String(letters) }
    return String(letters).replacing(/(\p{L}-)(\p{L})/) { "\($0.1)\(joined)\($0.2)" }
  }

  /// Two words are held together so that no line ends in a short one alone. Large text has two or three
  /// words to a line, and there the pair leaves the word before it alone.
  public static func drawn(_ phrase: Phrase, _ text: TextSize) -> String {
    let words = phrase.drawn(atLargeText: text.isAccessibility)
    guard text.isAccessibility else { return words }
    return words.replacing(/(\p{L})\u{a0}(\p{L})/) { "\($0.1) \($0.2)" }
  }

  /// Each piece that stays on one line.
  public static func pieces(_ words: String) -> [String] {
    words.split { $0 == " " || $0 == "\n" }.map(String.init)
  }

  public static func lines(_ words: String) -> [String] {
    words.split(separator: "\n").map(String.init)
  }

  public static func longest(_ words: String) -> Int { pieces(words).map(\.count).max() ?? 0 }

  /// The words with each time as wide as a time gets, for the room they may need. Nought is the widest
  /// digit in our type, and "pm" is wider than "am".
  public static func atLongest(_ words: String) -> String {
    words.replacing(
      /\b(noon|midnight|\d{1,2}:\d{2}\s[ap]m)\b/, with: Format.time(TimeOfDay(22)))
  }

  /// Whether a phrase has to be measured before it's drawn. Short words and a time fit anywhere at
  /// the usual sizes, where only a long number may not.
  public static func mayNotFit(_ words: String, _ text: TextSize) -> Bool {
    let kept = held(words, text)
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
}

extension Page {
  /// Whether a time on it can be changed there.
  public var stepsTimes: Bool {
    parts.contains {
      if case .steppers(let steppers) = $0 { steppers.contains(where: \.steps) } else { false }
    }
  }
}
