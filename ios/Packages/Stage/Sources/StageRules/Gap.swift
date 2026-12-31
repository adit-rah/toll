import Look
import Pages

/// What a thing on a page is to the things around it: that decides how far apart they stand.
public enum BlockKind: Sendable, Equatable, CaseIterable {
  case title, lead, words, note, heading, list, answers, chart, windows, other
  /// What a tap on the button under it confirms.
  case fine
  case button
  /// A block that isn't the white button.
  case quietButton
  /// A button that's only words.
  case wordsButton
}

extension BlockKind {
  /// The one table of the gaps on a page, from letter to letter. No screen picks one.
  public static func gap(_ above: BlockKind, _ below: BlockKind, on layout: Page.Layout) -> Gap {
    // A quiet block stands close under its list. The white button keeps its distance.
    if (above, below) == (.list, .quietButton) { return .byButton }
    // Everywhere else a block is a button, white or quiet.
    let above = above == .quietButton ? .button : above
    let below = below == .quietButton ? .button : below
    return switch (above, below) {
    case (.title, .lead), (_, .fine), (.chart, .note), (.answers, .note), (.note, .button): .words
    case (.words, .words), (.words, .note), (.lead, .note), (.note, .note): .words
    // On a view the sentence under the words is another matter.
    case (.lead, .words): layout == .view ? .byButton : .words
    case (.note, .title): .label
    // A page for reading says what it's about, and then the list begins.
    case (.lead, .list), (.lead, .heading): layout == .list ? .groups : .introduces
    case (.lead, .button): layout == .list ? .byButton : .introduces
    case (.words, .button), (.answers, .list), (_, .wordsButton), (.wordsButton, _),
      (.button, .words), (.button, .lead), (.button, .note):
      .byButton
    // Tonight’s buttons, and "I’m up", belong to the lines over them.
    case (.list, .button), (.list, .answers): layout == .home ? .byButton : .introduces
    case (.button, .button), (.answers, .answers): .blocks
    case (.heading, _): .words
    case (.title, .heading), (.note, .heading): .introduces
    case (_, .heading), (.button, _): .groups
    case (.list, .list): .lists
    default: .introduces
    }
  }
}
