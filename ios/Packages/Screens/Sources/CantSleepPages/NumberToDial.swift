import Foundation

/// What to dial for a number as a contact has it, or nil when any part of it can't be understood. A
/// wrong number is worse than none, so nothing is ever left out and the rest dialed.
public struct NumberToDial: Sendable, Equatable {
  /// Digits, a "+" only at the start, and pauses: "," goes on after a moment, ";" waits for a tap.
  public let text: String

  public init?(_ saved: String) {
    let mark = /(?i:extension|ext\.?|x)\s*:?\s*([0-9]+)\s*$/
    var number = Self.plain(saved)
    var after = ""
    if let found = number.firstMatch(of: mark) {
      after = String(found.output.1)
      number.removeSubrange(found.range)
    }
    if let pause = number.firstIndex(where: Self.isPause) {
      // An extension is dialed after a pause, unless the contact has one there already.
      let rest = number[pause...].filter { !Self.isBetween($0) }
      after =
        after.isEmpty || rest.last.map(Self.isPause) == true ? rest + after : rest + "," + after
      number.removeSubrange(pause...)
    } else if !after.isEmpty {
      after = "," + after
    }
    // "+44 (0)20": whether to dial that 0 depends on where from.
    if number.contains(/[+0-9].*\(\s*0\s*\)/) { return nil }
    number.removeAll(where: Self.isBetween)
    guard number.wholeMatch(of: /\+?[0-9]{2,15}/) != nil, after.wholeMatch(of: /[0-9,;]*/) != nil
    else { return nil }
    text = number + after
  }

  private static func isPause(_ letter: Character) -> Bool { letter == "," || letter == ";" }

  /// What people write between digits, and never dial.
  private static func isBetween(_ letter: Character) -> Bool {
    letter.isWhitespace || "().-\u{2010}\u{2011}\u{2012}\u{2013}\u{2014}".contains(letter)
  }

  /// Contacts may hold digits of another script, and marks that only say which way to write.
  private static func plain(_ saved: String) -> String {
    var plain = ""
    for scalar in saved.unicodeScalars where scalar.properties.generalCategory != .format {
      if scalar.properties.generalCategory == .decimalNumber,
        let value = scalar.properties.numericValue
      {
        plain += String(Int(value))
      } else {
        plain.unicodeScalars.append(scalar == "\u{FF0B}" ? "+" : scalar)
      }
    }
    return plain
  }
}
