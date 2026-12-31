import Look
import Pages

/// What a thing on a page is to the things around it: that decides how far apart they stand.
public enum BlockKind: Sendable, Equatable, CaseIterable {
  case title, lead, words, note, heading, list, answers, chart, windows, other
  /// A small line, one time or number, a small line.
  case time
  /// Rows that are only read.
  case facts
  /// A row that's a window, their own.
  case windowRow
  /// A check, and what's done.
  case done
  /// What a tap on the button under it confirms.
  case fine
  case button
  /// A block that isn't the white button.
  case quietButton
  /// A button that's only words.
  case wordsButton
}

extension BlockKind {
  var isRows: Bool { [.list, .facts, .windowRow].contains(self) }

  /// The one table of the gaps on a page, from letter to letter. No screen picks one.
  public static func gap(_ above: BlockKind, _ below: BlockKind, on layout: Page.Layout) -> Gap {
    switch (above, below) {
    // A quiet block stands close under its list. The white button keeps its distance.
    case (.list, .quietButton): .byButton
    // Everywhere else a block is a button, white or quiet.
    case (.quietButton, _): gap(.button, below, on: layout)
    case (_, .quietButton): gap(above, .button, on: layout)
    // The rows after them go on from them, and aren't another list.
    case (.facts, .list): .introduces
    case (.title, .windowRow): .byButton
    // To everything else they're rows like any others.
    case (.facts, _), (.windowRow, _): gap(.list, below, on: layout)
    case (_, .facts), (_, .windowRow): gap(above, .list, on: layout)
    case (.title, .lead), (_, .fine), (.chart, .note), (.answers, .note), (.note, .button): .words
    // Over a button they're about what a tap asks for, and not more of the line under the title.
    case (.lead, .words) where layout == .view: .introduces
    case (.words, .words), (.words, .note), (.lead, .words), (.lead, .note), (.note, .note):
      .words
    case (.note, .title): .label
    // A page for reading says what it's about, and then the list begins.
    case (.lead, .list), (.lead, .heading): layout == .list ? .groups : .introduces
    case (.lead, .button): layout == .list ? .byButton : .introduces
    case (.words, .button), (.answers, .list), (_, .wordsButton), (.wordsButton, _),
      (.done, .button),
      (.button, .words), (.button, .lead), (.button, .note):
      .byButton
    // Tonight’s buttons, and "I’m up", belong to the lines over them.
    case (.list, .button), (.list, .answers): layout == .home ? .byButton : .introduces
    case (.button, .button), (.answers, .answers): .blocks
    case (.heading, _): .words
    case (.title, .heading), (.note, .heading), (.time, .heading): .introduces
    case (_, .heading), (.button, _): .groups
    case (.list, .list): .lists
    default: .introduces
    }
  }
}
