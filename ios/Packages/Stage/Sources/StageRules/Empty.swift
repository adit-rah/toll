import Look
import Pages
import Promises

/// What something leaves empty over its first letter and under its last. A page takes it off its gaps,
/// so that those are measured from letter to letter.
public struct Empty: Equatable, Sendable {
  public let above: Double
  public let below: Double
  /// How much of that is a row's own room and no part of a line of words. Something else may stand in
  /// it, where a gap from letter to letter is less than the two leave together.
  public let bare: Double

  public init(_ above: Double, _ below: Double, bare: Double = 0) {
    (self.above, self.below, self.bare) = (above, below, bare)
  }

  /// What begins and ends with its own edge, such as a block.
  public static let none = Empty(0, 0)

  /// Words by themselves, such as a title.
  public init(_ first: TypeStyle, _ last: TypeStyle? = nil, at text: TextSize) {
    self.init(first.empty(at: text), (last ?? first).emptyUnder(at: text))
  }

  /// A button that's only words is as tall as a finger needs.
  init(words light: LightLevel, _ text: TextSize) {
    let style = light.isNight ? TypeStyle.lockedButton : .button
    let each = (Metrics.tap - style.lineHeight) / 2 + style.empty(at: text)
    self.init(each, each)
  }
}

extension TextSize {
  /// How much bigger a style of iPhone's is than at the usual size. The large ones grow less.
  public func scale(_ style: TypeStyle.ScalesWith) -> Double {
    let sizes: [Double] =
      switch style {
      case .largeTitle: [31, 32, 33, 34, 36, 38, 40, 44, 48, 52, 56, 60]
      case .title: [25, 26, 27, 28, 30, 32, 34, 38, 43, 48, 53, 58]
      case .title2: [19, 20, 21, 22, 24, 26, 28, 34, 39, 44, 50, 56]
      case .title3: [17, 18, 19, 20, 22, 24, 26, 31, 37, 43, 49, 55]
      case .body: [14, 15, 16, 17, 19, 21, 23, 28, 33, 40, 47, 53]
      case .subheadline: [12, 13, 14, 15, 17, 19, 21, 25, 30, 36, 42, 49]
      }
    return sizes[rawValue] / sizes[Self.large.rawValue]
  }
}

extension TypeStyle {
  /// The empty part of a line over its capitals, and under the line they stand on, at a size of text.
  public func empty(at text: TextSize) -> Double { empty * text.scale(scalesWith) }

  /// Under its last line. The tails of large letters hang so far under it that the gaps have to grow
  /// with them. At the usual size those have them in already.
  public func emptyUnder(at text: TextSize) -> Double {
    empty(at: text) - Self.tail * size * max(0, text.scale(scalesWith) - 1)
  }

  private static let tail = 0.22
}

extension Gap {
  /// Between the last line of one thing and the first of the next. Two lines of one thing are further
  /// apart where the words are large.
  public func between(_ above: TypeStyle, _ below: TypeStyle, _ text: TextSize) -> Double {
    let gap = self == .lines && text.isAccessibility ? .label : self
    return gap.between(above.emptyUnder(at: text), below.empty(at: text))
  }

  /// Between two things on a page. They never stand closer than two lines of one of them, as large words
  /// else would. The room a row has over and under its words is no line, so words may stand in it. What
  /// has an edge never does: a tap there would be the row's.
  public func between(_ above: Empty, _ below: Empty) -> Double {
    let areBothWords = above.below > 0 && below.above > 0
    return max(areBothWords ? -above.bare - below.bare : 0, between(above.below, below.above))
  }
}

/// A picture with its name under it, in rows of them: a window in the app, or a friend's.
public enum NamedPicture {
  private static let toItsName = 14.0
  private static let toTheNext = 28.0

  /// What's left between the picture and the line its name is in.
  public static func overName(_ style: TypeStyle, _ text: TextSize) -> Double {
    toItsName - style.empty(at: text)
  }

  /// What's left between the line under one and the picture of the next.
  public static func overNext(_ text: TextSize) -> Double {
    toTheNext - TypeStyle.small.emptyUnder(at: text)
  }
}

extension RowLook {
  /// Of a row with these lines in it. A night row counts as emptier than most of them are by a point or
  /// two, one number for them all.
  func empty(detail: Bool, night: Bool, _ text: TextSize) -> Empty {
    // The first and the last of them leave no room of their own at the ends of the list.
    if isLock { return Empty(TypeStyle.heading.empty(at: text), 0) }
    let around =
      night && !text.isAccessibility ? Metrics.Row.emptyAtNight - lines.name.empty : above
    return Empty(
      around + lines.name.empty(at: text),
      around + (detail ? lines.detail : lines.name).emptyUnder(at: text), bare: around)
  }
}

extension [Row] {
  func empty(_ text: TextSize, _ light: LightLevel, on layout: Page.Layout) -> Empty {
    // A window by itself is as tall as its row.
    if count == 1, case .window = first?.mark { return .none }
    let arranged = contains { $0.mark == .handle || $0.mark == .fixed }
    let ends = [first, last].map { row in
      row.map {
        RowLook(
          $0, night: light.isNight, home: layout == .home, arranged: arranged, text
        ).empty(detail: $0.detail != nil, night: light.isNight, text)
      } ?? Empty.none
    }
    return Empty(ends[0].above, ends[1].below, bare: Swift.min(ends[0].bare, ends[1].bare))
  }
}

extension [Choice] {
  /// Of rows to tick. Answers that act at once are blocks, which leave nothing.
  func empty(_ text: TextSize, _ light: LightLevel) -> Empty {
    let ends = [first, last].map { choice in
      choice.map {
        RowLook($0, many: true, night: light.isNight, text)
          .empty(detail: $0.detail != nil, night: light.isNight, text)
      } ?? Empty.none
    }
    return Empty(ends[0].above, ends[1].below, bare: Swift.min(ends[0].bare, ends[1].bare))
  }
}

extension Part {
  /// Its check is a little lower than the line of words beside it.
  private static let overACheck = 3.0

  /// What it leaves empty over its first letter and under its last.
  public func empty(_ text: TextSize, _ light: LightLevel, on layout: Page.Layout) -> Empty {
    switch self {
    case .bigTime(_, let value, let below, _, _):
      Empty(
        .caption, below == nil ? BigNumber.style(value.text, home: true, text) : .lead, at: text)
    case .heading: Empty(.heading, at: text)
    case .smallHeading: Empty(.smallHeading, at: text)
    case .words: Empty(.lead, at: text)
    // Its check is taller than its letters.
    case .done:
      text.isAccessibility
        ? Empty(.button, at: text)
        : Empty(Self.overACheck, Self.overACheck)
    case .note, .factLine: Empty(.small, at: text)
    case .steps, .bullets: Empty(.body, at: text)
    case .countdown: Empty(.lead, .number, at: text)
    case .rows(let rows): rows.empty(text, light, on: layout)
    case .group(_, let rows):
      Empty(Empty(.heading, at: text).above, rows.empty(text, light, on: layout).below)
    case .choices(_, let choices, _, let many): many ? choices.empty(text, light) : .none
    case .steppers(let steppers):
      Empty(
        Empty(.small, at: text).above,
        steppers.contains(where: \.steps) ? 0 : Empty(.number, at: text).below)
    case .button(let button):
      button.kind == .words ? Empty(words: light, text) : .none
    case .chart(let chart) where chart.kind == .nights && !chart.series.isEmpty:
      // Its lines end a little under the last time, so the time's own line isn't what it ends with.
      Empty(.small, at: text)
    case .timeBar, .chart, .dayBar, .listening, .windows, .friendWindows:
      Empty(0, Empty(.small, at: text).below)
    // Counted as rows of one line, though an icon makes each of them taller.
    case .appNames(_, _, let apps) where apps.areInRows:
      [Row("app", Phrase(""))].empty(text, light, on: layout)
    case .warning, .field, .undo, .appNames, .framed, .preview, .segments, .pair, .widget,
      .timePicker, .dayPicker, .progress, .shapes, .frameColors, .linkPreview:
      .none
    }
  }
}
