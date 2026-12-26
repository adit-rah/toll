import Foundation

/// The seven sizes, plus the buttons. Nothing is smaller than 15.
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

  /// The one big time.
  public static let hero = TypeStyle(56, 56, .medium, .largeTitle, tracking: -0.035)
  public static let title = TypeStyle(36, 40, .medium, .largeTitle, tracking: -0.03)
  /// Times in cards.
  public static let number = TypeStyle(28, 32, .medium, .title, tracking: -0.02)
  public static let heading = TypeStyle(22, 28, .medium, .title2, tracking: -0.02)
  /// The line under a headline.
  public static let lead = TypeStyle(20, 28, .regular, .title3)
  public static let body = TypeStyle(17, 24, .regular, .body)
  /// A row's name.
  public static let name = TypeStyle(17, 24, .semibold, .body)
  public static let button = TypeStyle(17, 22, .semibold, .body)
  /// Second lines and chart labels.
  public static let small = TypeStyle(15, 20, .regular, .subheadline)

  // After the lock, for someone half asleep.
  public static let lockedButton = TypeStyle(20, 26, .semibold, .title3)
  public static let lockedChoice = TypeStyle(20, 26, .semibold, .title3)
  public static let lockedChoiceDetail = TypeStyle(17, 24, .regular, .body)

  public static let all = [
    hero, title, number, heading, lead, body, name, button, small, lockedButton, lockedChoice,
    lockedChoiceDetail,
  ]
}
