import Pages
import Promises

/// What can be tapped on a page and where it is, so that a page that changes what it holds can tell
/// which of them have come or moved.
public struct Controls: Sendable, Equatable {
  public let page: PageID
  /// Where each is, by the id its tap sends.
  private var held: [String: String] = [:]

  public init(_ page: Page) {
    self.page = page.id
    // The page's own buttons hang from the bottom, so they're counted from there.
    let pinned = [page.main].compactMap { $0 } + page.others
    for (place, button) in pinned.reversed().enumerated() {
      held[button.id] = "bottom \(place)"
    }
    if let corner = page.corner { held[corner.id] = "corner" }
    // Tonight's list hangs from the bottom, and so does what stands near the thumb under a view. The
    // others hang from the top. So do the rows of each.
    let low = page.layout == .home ? page.parts.count : page.partsNearTheThumb
    let first = page.parts.count - low
    for (place, part) in page.parts.enumerated() {
      let hangs = place >= first
      let controls = Self.controls(part)
      for (index, id) in (hangs ? controls.reversed() : controls).enumerated() {
        held[id] =
          hangs ? "low \(page.parts.count - place).\(index)" : "part \(place).\(index)"
      }
    }
  }

  var ids: Set<String> { Set(held.keys) }

  /// The ones that are new or have moved. Empty for another page.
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

  private static func controls(_ part: Part) -> [String] {
    switch part {
    case .button, .pair: return part.buttons.map(\.id)
    case .warning(_, _, let action): return action.map { [$0.id] } ?? []
    case .rows(let rows), .group(_, let rows): return rows.map(\.id)
    case .choices(let id, let choices, _, _), .segments(let id, let choices, _),
      .shapes(let id, let choices, _):
      return choices.map { "\(id)/\($0.id)" }
    case .windows(let id, let choices, _, _): return choices.map { "\(id)/\($0.id.rawValue)" }
    case .frameColors(let id, let colors, _): return colors.map { "\(id)/\($0.frame.rawValue)" }
    case .friendWindows(let tiles): return tiles.map(\.id.uuidString)
    case .framed(_, let hold): return hold.map { [$0.id] } ?? []
    case .bigTime(_, _, _, _, let opens): return opens.map { [$0] } ?? []
    case .undo(let id, _, _): return [id]
    case .steppers(let steppers): return steppers.map(\.id)
    case .heading, .smallHeading, .words, .done, .note, .factLine, .chart, .field,
      .countdown,
      .appNames,
      .preview,
      .dayBar, .widget, .timePicker, .dayPicker, .listening, .progress, .steps, .bullets,
      .linkPreview:
      return []
    }
  }
}
