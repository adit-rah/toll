import Foundation

/// Every style of words. Nothing that's read is smaller than 15.
public struct TypeStyle: Sendable, Hashable {
  public let size: Double
  public let lineHeight: Double
  public let weight: Weight
  /// As a share of the size.
  public let tracking: Double
  /// Which of iPhone's text styles it grows with, up to the largest size.
  public let scalesWith: ScalesWith

  public enum Weight: Int, Sendable, CaseIterable {
    case regular = 400
    case medium = 500
    case semibold = 600
    /// No style is drawn in it until someone asks for bold words.
    case bold = 700

    /// The next one up, for iPhone's Bold Text. Our faces are our own, so iPhone can't do it for us.
    public var bolder: Weight { Weight(rawValue: rawValue + 100) ?? .bold }

    /// The names of the font file's own weights.
    public var faceName: String {
      switch self {
      case .regular: "Figtree-Regular"
      case .medium: "Figtree-Medium"
      case .semibold: "Figtree-SemiBold"
      case .bold: "Figtree-Bold"
      }
    }
  }

  /// What the words are drawn in, with or without Bold Text.
  public func weight(boldText: Bool) -> Weight { boldText ? weight.bolder : weight }

  public func face(boldText: Bool) -> String { weight(boldText: boldText).faceName }

  public enum ScalesWith: Sendable, Hashable {
    case largeTitle, title, title2, title3, body, subheadline
  }

  init(
    _ size: Double, _ lineHeight: Double, _ weight: Weight, _ scalesWith: ScalesWith,
    tracking: Double = 0
  ) {
    self.size = size
    self.lineHeight = lineHeight
    self.weight = weight
    self.scalesWith = scalesWith
    self.tracking = tracking
  }

  /// The empty part of a line over its capitals, and the same under the line they stand on. The
  /// letters of the font sit in the middle of their line. Gaps are measured without it.
  public var empty: Double { (lineHeight - Self.capitals * size) / 2 }

  /// How tall a capital is, as a share of the size.
  public static let capitals = 0.7

  /// "pm" after a big time is this much of its size, and this far after it.
  public static let unit = (size: 0.5, before: 0.14)

  /// The one big time.
  public static let hero = TypeStyle(66, 66, .medium, .largeTitle, tracking: -0.04)
  /// A time that can be changed.
  public static let number = TypeStyle(44, 48, .medium, .largeTitle, tracking: -0.03)
  public static let title = TypeStyle(34, 40, .medium, .largeTitle, tracking: -0.022)
  public static let heading = TypeStyle(20, 26, .semibold, .title3)
  /// The line under a title.
  public static let lead = TypeStyle(17, 24, .regular, .body)
  public static let body = lead
  /// The small line over the big time.
  public static let caption = TypeStyle(17, 24, .medium, .body)
  /// A row's name, and the one that has a second line or stands out.
  public static let name = TypeStyle(17, 22, .medium, .body)
  public static let strongName = TypeStyle(17, 22, .semibold, .body)
  public static let button = TypeStyle(17, 24, .semibold, .body)
  /// Second lines, values and chart labels.
  public static let small = TypeStyle(15, 20, .regular, .subheadline)
  public static let smallHeading = TypeStyle(15, 20, .semibold, .subheadline)
  /// − and +.
  public static let sign = TypeStyle(24, 28, .medium, .title2)
  /// Under a tab's picture, as iPhone's own are. It doesn't grow: holding a tab shows it large.
  public static let tab = TypeStyle(12, 14, .semibold, .subheadline)

  // After the lock, for someone half asleep.
  public static let lockedLead = TypeStyle(20, 28, .regular, .title3)
  public static let lockedButton = TypeStyle(20, 24, .semibold, .title3)
  public static let lockedChoice = heading
  public static let lockedChoiceDetail = TypeStyle(17, 23, .regular, .body)

  /// For a time in a card, until the cards are gone.
  public static let cardNumber = TypeStyle(28, 32, .medium, .title, tracking: -0.02)

  /// All that grow with the size someone asked iPhone for.
  public static let all = [
    hero, number, title, heading, lead, caption, name, strongName, button, small, smallHeading,
    sign,
    lockedLead, lockedButton, lockedChoiceDetail, cardNumber,
  ]
}
