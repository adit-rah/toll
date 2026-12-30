import Pages
import Promises

/// Every page of a feature that taps can reach at one moment, with every step they ask for. For what
/// one feature's own pages must always or never say.
public struct EveryPage<F: Feature> {
  public private(set) var pages: [Page] = []
  public private(set) var steps: [PageStep] = []
  /// Each page as it was walked, with the state that draws it.
  public private(set) var reached: [(page: PageID, state: F.State)] = []

  private static var statesKept: Int { 12 }

  public init(_ feature: F.Type, at now: Snapshot) {
    var waiting = F.pages.map { ($0, F.start($0, now)) }
    var seen: [PageID: [F.State]] = [:]
    var next = 0
    while next < waiting.count {
      let (id, state) = waiting[next]
      next += 1
      // A wheel has a state for every time on it.
      let states = seen[id, default: []]
      guard states.count < Self.statesKept, !states.contains(state) else { continue }
      seen[id, default: []].append(state)
      let page = F.page(id, state, now)
      pages.append(page)
      reached.append((id, state))
      for input in page.taps(at: now.now) + [.leftAlone] { tap(input, id, state, now, &waiting) }
    }
  }

  private mutating func tap(
    _ input: PageInput, _ id: PageID, _ state: F.State, _ now: Snapshot,
    _ waiting: inout [(PageID, F.State)], answered: Int = 0
  ) {
    var after = state
    let asked = F.tap(input, on: id, &after, now)
    steps += asked
    var shown = id
    for case .go(let next) in asked where F.pages.contains(next) { shown = next }
    waiting.append((shown, after))
    // An answer can ask again, and a page that can't be answered would ask for ever.
    for case .ask(let question) in asked where answered < 2 {
      for answer in [true, false] {
        tap(.answered(question, answer), id, after, now, &waiting, answered: answered + 1)
      }
    }
  }
}

extension Page {
  /// Every sentence it shows or says.
  public var sentences: [String] {
    func phrases(_ value: Any) -> [String] {
      if let phrase = value as? Phrase { return [phrase.text] + [phrase.spoken].compactMap { $0 } }
      return Mirror(reflecting: value).children.flatMap { phrases($0.value) }
    }
    return phrases(self).map(plain)
  }

  /// The page as someone reads it, a line for each thing on it.
  public var read: [String] {
    func join(_ words: Phrase?...) -> String {
      words.compactMap { $0.map { plain($0.text) } }
        .joined(separator: " | ")
    }
    let middle = parts.flatMap { part -> [String] in
      switch part {
      case .rows(let rows): rows.map { join($0.time, $0.name, $0.detail) }
      case .choices(_, let some, _, _): some.map { join($0.name, $0.detail) }
      case .warning(let line, let detail, let action): [join(line, detail, action?.label)]
      case .card(let card): [join(card.title, card.detail)]
      case .words(let words), .note(let words), .heading(let words): [join(words)]
      default: []
      }
    }
    let buttons = ([main].compactMap { $0 } + others).map { join($0.label) }
    return ([title, lead].compactMap { $0 }.map { join($0) } + middle + buttons)
  }

  public var warnings: [String] {
    parts.compactMap { if case .warning(let line, _, _) = $0 { line.text } else { nil } }
  }
}

private func plain(_ text: String) -> String {
  String(text.map { $0 == "\u{a0}" ? " " : $0 })
}
