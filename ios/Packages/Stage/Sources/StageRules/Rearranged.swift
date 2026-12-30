import Pages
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
    case .part(let part): "\(kind) " + part.name
    }
  }
}

extension Part {
  fileprivate var name: String {
    switch self {
    case .heading(let words), .words(let words), .note(let words), .warning(let words, _, _),
      .group(let words, _):
      words.letters
    case .choices(let id, _, _, _), .segments(let id, _, _), .windows(let id, _, _, _),
      .shapes(let id, _, _), .frameColors(let id, _, _), .field(let id, _, _, _, _),
      .timePicker(let id, _, _, _), .dayPicker(let id, _, _, _), .undo(let id, _, _),
      .dragToLock(let id, _, _):
      id
    case .button(let button): button.id
    case .bigTime: "bigTime"
    case .rows: "rows"
    case .card: "card"
    case .steppers: "steppers"
    case .timeBar: "timeBar"
    case .chart: "chart"
    case .countdown: "countdown"
    case .appNames: "appNames"
    case .friendWindows: "friendWindows"
    case .framed: "framed"
    case .preview: "preview"
    case .dayBar: "dayBar"
    case .widget: "widget"
    case .listening: "listening"
    case .progress: "progress"
    case .steps: "steps"
    case .bullets: "bullets"
    case .linkPreview: "linkPreview"
    }
  }
}

extension Phrase {
  var letters: String { text.filter(\.isLetter) }
}

extension Movement {
  /// Whether something comes, goes or moves between two looks at a page that stays. When only
  /// the words or the clock have changed, nothing does.
  public static func rearranges(_ from: Page, _ to: Page) -> Bool {
    guard from.id == to.id else { return false }
    return Controls(from) != Controls(to)
      || Arrangement.joined(from.parts).names != Arrangement.joined(to.parts).names
  }
}

extension PageInput {
  /// Whether what a tap changes on its page is seen to move there. Not what a finger has moved
  /// already, what's typed or spun, or a page that's about to go.
  public func isSeenMoving(_ steps: [PageStep], from before: Page, to after: Page?) -> Bool {
    if case .move = self { return false }
    let turnsPage = steps.contains {
      switch $0 {
      case .go, .back, .close: true
      default: false
      }
    }
    return !turnsPage && (isTouch || after.map { Movement.rearranges(before, $0) } == true)
  }
}
