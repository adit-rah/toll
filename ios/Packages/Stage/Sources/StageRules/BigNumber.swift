import Look

/// A large time or length, taken apart: its numbers are large and what they count is half their size.
/// "11:10 pm", "7 h 13 min", "11:10 pm to 7:00 am". Anything else is one piece.
public enum BigNumber {
  public struct Piece: Equatable, Sendable {
    public let text: String
    public let isUnit: Bool
    /// The room before it, as a share of the numbers' size.
    public let before: Double

    public init(_ text: String, isUnit: Bool = false, before: Double = 0) {
      (self.text, self.isUnit, self.before) = (text, isUnit, before)
    }
  }

  private static let units: Set = ["am", "pm", "h", "min"]
  /// Either side of "to", and between "7 h" and "13 min".
  private static let aroundTo = 0.16
  private static let afterUnit = 0.2

  public static func pieces(_ words: String) -> [Piece] {
    let parts = words.split { $0 == " " || $0 == "\u{a0}" }.map(String.init)
    var pieces: [Piece] = []
    for part in parts {
      let last = pieces.last
      if part.first?.isNumber == true, part.allSatisfy({ $0.isNumber || $0 == ":" }) {
        if last?.isUnit == false { return [Piece(words)] }
        let before = last == nil ? 0 : last?.text == "to" ? aroundTo : afterUnit
        pieces.append(Piece(part, before: before))
      } else if units.contains(part), last?.isUnit == false {
        let unit = TypeStyle.unit
        pieces.append(Piece(part, isUnit: true, before: unit.size * unit.before))
      } else if part == "to", last?.isUnit == true {
        pieces.append(Piece(part, isUnit: true, before: aroundTo))
      } else {
        return [Piece(words)]
      }
    }
    return pieces.isEmpty ? [Piece(words)] : pieces
  }

  /// How large the one big thing on a page is. Words there, such as "Locking is off", are as large as a
  /// title once the text is: at the size of the numbers they'd shrink to stay on their line.
  public static func style(_ words: String, home: Bool, _ text: TextSize) -> TypeStyle {
    guard home else { return .number }
    return text.isAccessibility && words.first?.isNumber != true ? .title : .hero
  }

  /// How far a large number goes to the left, as a share of its size, so that its ink begins where that
  /// of the small words does. The empty part before a digit is the font's own.
  public static func toTheLeft(_ words: String, tabular: Bool) -> Double {
    guard let first = words.first?.wholeNumberValue, first < 10 else { return 0 }
    let empty = tabular ? tabularEmpty[first] : ownEmpty[first]
    return max(0, empty - likeSmallWords)
  }

  private static let ownEmpty = [
    0.043, 0.056, 0.027, 0.054, 0.039, 0.055, 0.043, 0.039, 0.051, 0.030,
  ]
  private static let tabularEmpty = [
    0.034, 0.145, 0.064, 0.090, 0.041, 0.080, 0.071, 0.081, 0.057, 0.058,
  ]
  private static let likeSmallWords = 0.015
}
