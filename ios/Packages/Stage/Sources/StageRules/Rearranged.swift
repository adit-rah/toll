import Pages
import Promises

extension [Block] {
  /// What each is told apart by while the page stays, so that one that comes or goes takes no other's
  /// place. What has an id goes by that. Anything else goes by its kind and its words, and belongs to
  /// the heading it stands under.
  public var names: [String] {
    var (seen, heading) = ([String: Int](), "")
    return map { block in
      if case .part(.heading(let words)) = block { heading = words.letters }
      let name = "\(block.kind) " + (block.id ?? "\(block.words) under \(heading)")
      seen[name, default: 0] += 1
      return "\(name) \(seen[name, default: 1])"
    }
  }
}

extension Block {
  fileprivate var id: String? {
    switch self {
    case .title, .lead, .fine, .leave, .window: "\(kind)"
    case .part(let part): part.id
    }
  }

  fileprivate var words: String {
    switch self {
    case .title, .lead, .fine, .leave, .window: ""
    case .part(let part): part.words
    }
  }
}

extension Part {
  fileprivate var id: String? {
    switch self {
    case .choices(let id, _, _, _), .segments(let id, _, _), .windows(let id, _, _, _),
      .shapes(let id, _, _), .frameColors(let id, _, _), .field(let id, _, _, _, _),
      .timePicker(let id, _, _, _), .dayPicker(let id, _, _, _), .undo(let id, _, _):
      id
    case .button(let button), .pair(let button, _): button.id
    case .steppers(let steppers): steppers.first?.id
    default: nil
    }
  }

  fileprivate var words: String {
    switch self {
    case .heading(let words), .smallHeading(let words), .words(let words), .done(let words),
      .note(let words), .factLine(let words),
      .warning(let words, _, _),
      .group(let words, _):
      words.letters
    // The line over a time says what it's the time of, so the two change together.
    case .bigTime(let above, _, _, _, _): "bigTime \(above.letters)"
    case .rows: "rows"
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
    case .choices, .segments, .windows, .shapes, .frameColors, .field, .timePicker, .dayPicker,
      .undo, .button, .pair, .steppers:
      ""
    }
  }
}

extension Phrase {
  /// Its words without what's counted, and without what a time is made of: "11:55 pm" turns into
  /// "midnight" and then "12:05 am", and it's still the same sentence.
  var letters: String {
    text.split { !$0.isLetter }.filter { !["am", "pm", "noon", "midnight"].contains($0) }.joined()
  }
}

extension Page {
  /// The numbers that say why they go no further: that line makes room for itself.
  fileprivate var limits: [String] {
    parts.flatMap { part -> [String] in
      guard case .steppers(let steppers) = part else { return [] }
      return steppers.filter { $0.why != nil }.map(\.id)
    }
  }
}

extension Page {
  /// All that can come to it or leave it by itself.
  fileprivate var held: Set<String> { Controls(self).ids.union(parts.map(Block.part).names) }
}

extension Movement {
  /// Whether something comes, goes or moves between two looks at a page that stays. When only
  /// the words or the clock have changed, nothing does.
  public static func rearranges(_ from: Page, _ to: Page) -> Bool {
    guard from.id == to.id else { return false }
    return Controls(from) != Controls(to) || from.limits != to.limits
      || from.parts.map(Block.part).names != to.parts.map(Block.part).names
  }
}

extension Movement {
  /// When what stays on a page starts for its new place, and is there. Where something leaves it waits
  /// for that to be gone: it lay over a button that was still fading. Nil where it's there at once.
  public static func restMoves(
    _ from: Page?, _ to: Page?, slides: Bool, in seconds: Double = StageNumbers.rearranges
  ) -> (from: Double, to: Double)? {
    let leaves =
      if let from, let to, from.id == to.id { !from.held.isSubset(of: to.held) } else { false }
    let begins = leaves ? StageNumbers.goes : 0
    if slides { return (begins, max(seconds, begins)) }
    return leaves ? (begins, begins + StageNumbers.onePicture) : nil
  }
}

extension PageInput {
  /// Whether what a tap changes on its page is seen to move there. Not what a finger has moved
  /// already, what's typed or spun, or a page that's about to go. A number that's held changes too
  /// often to fade, and so does all that changes with it.
  public func isSeenMoving(
    _ steps: [PageStep], from before: Page, to after: Page?, held: Bool = false
  ) -> Bool {
    if case .move = self { return false }
    let turnsPage = steps.contains {
      switch $0 {
      case .go, .back, .close: true
      default: false
      }
    }
    var changesInPlace = isTouch
    if case .step = self, held { changesInPlace = false }
    return !turnsPage && (changesInPlace || after.map { Movement.rearranges(before, $0) } == true)
  }
}
