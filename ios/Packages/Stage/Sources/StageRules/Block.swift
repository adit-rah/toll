import Look
import Pages
import Promises

/// One thing on a page: a part, or what the page says around its parts.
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

  public var kind: BlockKind {
    switch self {
    case .title: .title
    case .lead: .lead
    case .fine: .fine
    case .leave: .wordsButton
    case .window: .windows
    case .part(let part):
      switch part {
      case .heading, .smallHeading: .heading
      case .words, .bullets: .words
      case .note: .note
      case .factLine: .factLine
      case .rows(let rows):
        if rows.count == 1, case .window = rows[0].mark {
          .windowRow
        } else {
          part.isChosenFrom
            ? .ticks : rows.isEmpty || !rows.allSatisfy(\.isFact) ? .list : .facts
        }
      case .bigTime: .time
      case .done: .done
      case .appNames(_, _, let apps) where apps.areInRows: .list
      case .choices(_, _, _, let many): many ? .ticks : .answers
      case .chart, .dayBar: .chart
      case .friendWindows, .windows: .windows
      case .button(let button):
        switch button.kind {
        case .words: .wordsButton
        case .quiet: .quietButton
        case .main, .delete: .button
        }
      case .pair: .button
      // No default, here or below, so whoever adds a part is asked about it.
      case .steppers, .field, .countdown, .undo, .appNames, .framed, .preview,
        .segments, .widget, .warning, .group, .timePicker, .dayPicker, .listening, .progress,
        .steps,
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
    if case .part(let part) = self { part.isProgress } else { false }
  }

  var isWords: Bool {
    guard case .part(let part) = self else { return false }
    switch part {
    case .words, .done, .note, .factLine, .bigTime: return true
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

  /// A row, or something to set. No words, no picture, and no button: that's never what a page is for.
  public var isUsed: Bool {
    switch self {
    case .rows, .group, .choices, .steppers, .segments, .timePicker, .dayPicker, .shapes,
      .frameColors:
      true
    case .appNames(_, _, let apps): apps.areInRows
    case .bigTime, .heading, .smallHeading, .words, .done, .note, .factLine, .warning, .chart,
      .countdown, .undo, .windows, .friendWindows, .framed, .preview, .button, .pair,
      .dayBar, .widget, .listening, .progress, .steps, .bullets, .linkPreview, .field:
      false
    }
  }

  /// A tap on it acts or leads on at once. It stands near the thumb, and what's only set does not.
  var isForAThumb: Bool {
    switch self {
    case .choices(_, _, _, let many): !many
    case .button, .pair, .undo, .segments: true
    case .rows(let rows):
      rows.contains {
        switch $0.end {
        // Where its button was, so turning the last one on moves nothing.
        case .opens, .leaves, .button, .done: true
        case .nothing, .toggle, .tick, .apps: false
        }
      }
    default: false
    }
  }

  /// Plain words, or how far along a page is.
  var isSaid: Bool {
    switch self {
    case .words, .note, .factLine, .progress: true
    default: false
    }
  }

  var isProgress: Bool { if case .progress = self { true } else { false } }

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
  /// Something that's known, with its value.
  fileprivate var isFact: Bool {
    if case .nothing(.some) = end { true } else { false }
  }

  public var isTappable: Bool {
    switch end {
    case .nothing, .done: false
    default: true
    }
  }
}

extension LightLevel {
  /// After the lock the line under a title is larger, for someone half asleep.
  public var lead: TypeStyle { isNight ? .lockedLead : .lead }
}
