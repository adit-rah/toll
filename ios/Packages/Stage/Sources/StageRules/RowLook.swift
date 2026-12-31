import Look
import Pages
import Promises

/// A name and the line under it, wherever the two stand: in a row, in a block, under a window. After
/// the lock both are larger and further apart.
public struct LinesLook: Equatable, Sendable {
  public let name: TypeStyle
  public let detail: TypeStyle
  public let gap: Gap

  /// `strong` is for a name that stands out: it has a second line or a time, or it's in a block.
  public init(strong: Bool, night: Bool) {
    name = night ? .lockedChoice : strong ? .strongName : .name
    detail = night ? .lockedChoiceDetail : .small
    gap = night ? .blocks : .lines
  }

  /// How tall the lines are at the usual size of text.
  func height(detail second: Bool) -> Double {
    guard second else { return name.lineHeight }
    return name.lineHeight + gap.between(name.empty, detail.empty) + detail.lineHeight
  }
}

/// How tall a row or a block is, and what it leaves over and under its words. Words that take
/// another line make it taller by that line alone.
public struct RowLook: Equatable, Sendable {
  public let lines: LinesLook
  public let height: Double
  /// The room over its lines and under them.
  public let above: Double
  public let below: Double
  /// A thing of its own, such as a lock with its apps in a line under its words.
  public let isLock: Bool

  /// Rows of one line after the lock, and on Tonight, where the view takes the room.
  static let oneLineAtNight = 64.0
  static let comingAtNight = 56.0
  /// At the largest text its height is the words' own, and this.
  static let atLargeText = 18.0

  /// As far from the line over it to its name as from its apps to the line under it.
  private init(lockIn text: TextSize) {
    (lines, height, isLock) = (LinesLook(strong: true, night: true), 0, true)
    above = Gap.introduces.between(TypeStyle.heading.empty(at: text), 0)
    below = Gap.introduces.rawValue
  }

  private init(_ lines: LinesLook, detail: Bool, height: Double, _ text: TextSize) {
    (self.lines, self.height, isLock) = (lines, height, false)
    above = text.isAccessibility ? Self.atLargeText : (height - lines.height(detail: detail)) / 2
    below = above
  }

  /// In a list that can be put in another order every row is as tall as the tallest kind.
  public init(
    _ row: Row, night: Bool, home: Bool, arranged: Bool = false, _ text: TextSize
  ) {
    let two = row.detail != nil
    if row.below != nil {
      self.init(lockIn: text)
      return
    }
    let height =
      switch (night, two || arranged) {
      case (true, true): Metrics.Row.atNight
      case (true, false): home ? Self.comingAtNight : Self.oneLineAtNight
      case (false, true): Metrics.Row.twoLines
      case (false, false): home ? Metrics.Row.coming : Metrics.Row.oneLine
      }
    let strong = two || row.time != nil || row.strong
    self.init(LinesLook(strong: strong, night: night), detail: two, height: height, text)
  }

  /// An answer: a block that does something at once, or a row to tick where there may be several.
  public init(_ choice: Choice, many: Bool, night: Bool, _ text: TextSize) {
    let two = choice.detail != nil
    let height =
      switch (night, two) {
      case (true, true): Metrics.Block.atNight
      case (true, false): Self.oneLineAtNight
      case (false, true): Metrics.Block.height
      case (false, false): many ? Metrics.Row.oneLine : Metrics.Button.height
      }
    self.init(LinesLook(strong: true, night: night), detail: two, height: height, text)
  }
}

extension Card {
  /// A card that opens something is a row, until its page says so itself.
  public var row: Row? {
    guard let opens else { return nil }
    let rest = [label == nil ? nil : title, detail].compactMap { $0 }
    let words = rest.map(\.text).joined(separator: "\n")
    let detail = rest.isEmpty ? nil : Phrase(words, spoken: Reading.sentence(rest))
    return Row(
      opens, label ?? title, detail: detail, locked: locked,
      below: apps > 0 ? .apps(shown: apps, of: appsOf) : nil)
  }
}
