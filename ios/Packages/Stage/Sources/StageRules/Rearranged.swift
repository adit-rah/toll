import Promises

extension [Block] {
  /// What each is told apart by while the page stays, so that one that comes or goes takes no other's
  /// place. Words go by their letters: a time in them may change.
  public var names: [String] {
    var seen: [String: Int] = [:]
    return map { block in
      seen[block.name, default: 0] += 1
      return "\(block.name) \(seen[block.name, default: 1])"
    }
  }
}

extension Block {
  fileprivate var name: String {
    switch self {
    case .card(let card, _): "card " + (card.opens ?? (card.label ?? card.title).letters)
    case .buttons(let buttons): "buttons " + (buttons.first?.id ?? "")
    case .part(let part): part.name
    }
  }
}

extension Part {
  fileprivate var name: String {
    switch self {
    case .heading(let words): "heading " + words.letters
    case .words(let words): "words " + words.letters
    case .note(let words): "note " + words.letters
    case .warning(let words, _, _): "warning " + words.letters
    case .group(let title, _): "group " + title.letters
    case .button(let button): "button " + button.id
    case .choices(let id, _, _, _), .segments(let id, _, _), .windows(let id, _, _, _),
      .shapes(let id, _, _), .frameColors(let id, _, _), .field(let id, _, _, _, _),
      .timePicker(let id, _, _, _), .dayPicker(let id, _, _, _), .undo(let id, _, _),
      .dragToLock(let id, _, _):
      "control " + id
    case .rows: "rows"
    case .steppers: "steppers"
    case .card: "card"
    case .appNames, .friendWindows, .framed, .preview, .linkPreview, .widget: "shown"
    case .chart, .timeBar, .dayBar, .progress, .countdown: "measured"
    case .bigTime, .listening, .steps, .bullets: "other"
    }
  }
}

extension Phrase {
  fileprivate var letters: String { text.filter(\.isLetter) }
}

extension Movement {
  /// Whether something comes, goes, moves or turns between two looks at a page that stays. When only
  /// the words or the clock have changed, nothing does.
  public static func rearranges(_ from: Page, _ to: Page) -> Bool {
    guard from.id == to.id else { return false }
    return Controls(from) != Controls(to)
      || Arrangement.joined(from.parts).names != Arrangement.joined(to.parts).names
  }
}
