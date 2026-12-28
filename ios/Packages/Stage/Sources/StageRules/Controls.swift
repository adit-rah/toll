import Promises

/// What can be tapped on a page and where it is, so that a page that changes what it holds can tell
/// which of them a finger coming down now didn't aim at.
public struct Controls: Sendable, Equatable {
  public let page: PageID
  /// Each by the id its tap sends. The value says where it is and what it reads.
  private var held: [String: String] = [:]

  public init(_ page: Page) {
    self.page = page.id
    // The page's own buttons hang from the bottom, so they're counted from there.
    let pinned = [page.main].compactMap { $0 } + page.others
    for (place, button) in pinned.reversed().enumerated() {
      held[button.id] = "bottom \(place) \(button.label.text)"
    }
    if let corner = page.corner { held[corner.id] = "corner \(corner.label.text)" }
    for (place, part) in page.parts.enumerated() {
      for (index, control) in Self.controls(part).enumerated() {
        held[control.id] = "part \(place).\(index) \(control.label)"
      }
    }
  }

  /// The ones that are new, moved or read differently. Empty for another page, which is held whole.
  public func changed(since before: Controls) -> Set<String> {
    guard page == before.page else { return [] }
    let changed = held.filter { before.held[$0.key] != $0.value }.map(\.key)
    // Someone who needs out mustn't be made to tap twice.
    return Set(changed).filter { !($0.hasSuffix(StageNumbers.urgent) && before.held[$0] != nil) }
  }

  /// The id a tap is held by.
  public static func id(of input: PageInput) -> String? {
    switch input {
    case .tap(let id), .toggle(let id, _), .step(let id, _), .move(let id, _): id
    case .choose(let id, let choice): "\(id)/\(choice)"
    case .type, .time, .day, .answered, .choseApps, .failed, .heard, .leftAlone: nil
    }
  }

  private static func controls(_ part: Part) -> [(id: String, label: String)] {
    func button(_ button: PageButton) -> (String, String) { (button.id, button.label.text) }
    switch part {
    case .button(let one): return [button(one)]
    case .warning(_, _, let action): return action.map { [button($0)] } ?? []
    case .rows(let rows), .group(_, let rows): return rows.map { ($0.id, $0.name.text) }
    case .choices(let id, let choices, _, _), .segments(let id, let choices, _),
      .shapes(let id, let choices, _):
      return choices.map { ("\(id)/\($0.id)", $0.name.text) }
    case .card(let card): return card.opens.map { [($0, card.title.text)] } ?? []
    case .bigTime(_, _, _, _, let opens): return opens.map { [($0, "")] } ?? []
    case .undo(let id, let label, _): return [(id, label.text)]
    case .steppers(let steppers): return steppers.map { ($0.id, $0.name.text) }
    case .dragToLock(let id, _, _): return [(id, "")]
    default: return []
    }
  }
}
