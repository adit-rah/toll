import Foundation

/// The rare screens' rule (#284, D161): what is empty, wrong or once-only says its status in one
/// short sentence, as onboarding does (D152), with one way on beside it. Tested against every
/// such line in `Copy`.
public enum RareLine {
  /// The most words a status line has. D152's longest step lines run to 15.
  public static let shortWords = 16

  /// One sentence (a full stop, question mark or exclamation inside it ends one), of at most
  /// `shortWords` words.
  public static func isShort(_ line: String) -> Bool {
    sentences(line) == 1 && words(line) <= shortWords
  }

  static func sentences(_ line: String) -> Int {
    let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return 0 }
    let inside = trimmed.dropLast()
    var count = 1
    var previous: Character?
    for character in inside {
      if character.isWhitespace, let previous, ".?!".contains(previous) { count += 1 }
      previous = character
    }
    return count
  }

  static func words(_ line: String) -> Int {
    line.split(whereSeparator: { $0.isWhitespace }).count
  }
}
