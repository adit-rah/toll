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
    if Self.mayHaveExtraZero(number) { return nil }
    number.removeAll(where: Self.isBetween)
    guard number.wholeMatch(of: /\+?[0-9]{2,15}/) != nil, after.wholeMatch(of: /[0-9,;]*/) != nil
    else { return nil }
    text = number + after
  }

  /// "+44 (0)20" and "+44 (020)": whether to dial that 0 depends on where from.
  private static func mayHaveExtraZero(_ number: String) -> Bool {
    number.contains(/[0-9].*\(\s*0/) || countryWithExtraZero(number) != nil
  }

  /// "+44" for "+44 (0)20" and "+44 020": there the 0 is only for calls inside the country. Not known
  /// for every country, and in Italy the 0 is dialed from abroad as well.
  static func countryWithExtraZero(_ saved: String) -> String? {
    let zeroIsForHome =
      /^\W*\+\W*(27|31|32|33|353|41|43|44|46|49|61|64|81|82|90|91)[^0-9]*0.*/
    return plain(saved).wholeMatch(of: zeroIsForHome).map { "+\($0.output.1)" }
  }

  private static func isPause(_ letter: Character) -> Bool { letter == "," || letter == ";" }

  /// What people write between digits, and never dial.
  private static func isBetween(_ letter: Character) -> Bool {
    letter.isWhitespace
      || "().-\u{2010}\u{2011}\u{2012}\u{2013}\u{2014}\u{2212}\u{30FC}".contains(letter)
  }

  /// A Japanese keyboard's wide "＋", "（" and "，" are the ordinary ones, drawn wider.
  private static func ordinary(_ scalar: Unicode.Scalar) -> Unicode.Scalar {
    let isWide = (0xFF01...0xFF5E).contains(scalar.value)
    return isWide ? Unicode.Scalar(scalar.value - 0xFEE0) ?? scalar : scalar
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
        plain.unicodeScalars.append(ordinary(scalar))
      }
    }
    return plain
  }
}
