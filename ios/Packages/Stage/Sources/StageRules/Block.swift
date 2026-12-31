import Look
import Pages
import Promises

/// One thing on a page, after the parts that belong together have been joined.
public enum Block: Sendable, Equatable {
  /// The page's title, with the small button at the end of its line.
  case title(Phrase?, PageButton?)
  case lead(Phrase)
  /// What a tap on the buttons under it confirms.
  case fine(Phrase)
  /// "Tap anywhere to close".
  case leave(Phrase)
  /// The window a page is about, where large words leave no view behind them.
  case window(Page.Picture)
  case part(Part)
  /// A card and the buttons that belong to it, inside its outline.
  case card(Card, [PageButton])

  public var kind: BlockKind {
    switch self {
    case .title: .title
    case .lead: .lead
    case .fine: .fine
    case .leave: .wordsButton
    case .card: .card
    case .window: .windows
    case .part(let part):
      switch part {
      case .heading, .smallHeading: .heading
      case .words, .bullets: .words
      case .note: .note
      case .rows: .list
      case .choices(_, _, _, let many): many ? .list : .answers
      case .card, .warning, .group: .card
      case .chart, .dayBar: .chart
      case .friendWindows, .windows: .windows
      case .button(let button): button.kind == .words ? .wordsButton : .button
      case .pair: .button
      // No default, here or below, so whoever adds a part is asked about it.
      case .bigTime, .steppers, .timeBar, .field, .countdown, .undo, .appNames, .framed, .preview,
        .segments, .widget, .dragToLock, .timePicker, .dayPicker, .listening, .progress, .steps,
        .shapes, .frameColors, .linkPreview:
        .other
      }
    }
  }

  /// What it leaves empty over its first letter and under its last.
  public func empty(_ text: TextSize, _ light: LightLevel, on layout: Page.Layout) -> Empty {
    switch self {
    case .title: Empty(.title, at: text)
    case .lead: Empty(light.lead, at: text)
    case .fine: Empty(.small, at: text)
    case .leave:
      Empty(leaveEmpty, leaveEmpty)
    case .window: .none
    case .part(let part): part.empty(text, light, on: layout)
    case .card(let card, let buttons):
      buttons.isEmpty ? Part.card(card).empty(text, light, on: layout) : .none
    }
  }

  private var leaveEmpty: Double {
    (Metrics.tap - TypeStyle.small.lineHeight) / 2 + TypeStyle.small.empty
  }

  /// Of a page's own buttons. No button holds none of them.
  func holds(_ button: PageButton?) -> Bool {
    guard let button, case .part(let part) = self else { return false }
    return part.buttons.contains(button)
  }

  var isFine: Bool { kind == .fine }

  var isNote: Bool {
    if case .part(.note) = self { true } else { false }
  }

  var isProgress: Bool {
    if case .part(.progress) = self { true } else { false }
  }

  var isWords: Bool {
    guard case .part(let part) = self else { return false }
    switch part {
    case .words, .note, .bigTime, .dragToLock: return true
    default: return false
    }
  }
}

extension Part {
  /// Something to read through before a button under it is tapped. One line on its own, such as "My
  /// weekends are different", is an extra and no list.
  var isWindows: Bool {
    if case .windows = self { true } else { false }
  }

  var isChosenFrom: Bool {
    switch self {
    case .choices(_, let choices, _, let many): many || choices.count > 1
    case .rows(let rows), .group(_, let rows):
      rows.contains { if case .tick = $0.end { true } else { false } }
    default: false
    }
  }
}

extension Row {
  public var isTappable: Bool {
    if case .nothing = end { return false }
    return true
  }
}

extension Card {
  /// One line that opens something, such as "Your weekly review is ready": smaller, with an arrow.
  public var isOneLine: Bool { label == nil && detail == nil && opens != nil && apps == 0 }
  /// Whatever opens something says so, however many lines it has.
  public var showsArrow: Bool { opens != nil }
}

extension LightLevel {
  /// After the lock the line under a title is larger, for someone half asleep.
  public var lead: TypeStyle { isNight ? .lockedLead : .lead }

  /// After the lock a choice does something at once, so it gets an arrow. Not under a picture:
  /// a question asked there is asked by day too, where its answers have none.
  public func choicesOpen(chosen: Set<String>, many: Bool, on layout: Page.Layout = .list) -> Bool {
    isNight && !many && chosen.isEmpty && layout != .view
  }
}
