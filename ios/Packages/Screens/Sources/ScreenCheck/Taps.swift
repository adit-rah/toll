import Foundation
import Promises

extension Page {
  /// Everything someone can do here, except leaving, which the stage does itself.
  public var taps: [PageInput] {
    let buttons = ([corner, main].compactMap { $0 } + others).filter(\.enabled)
    return buttons.map { .tap($0.id) } + parts.flatMap(\.taps)
  }

  /// Whether someone can get out: a way back, a tab or a button.
  public var hasWayOut: Bool { wayOut != nil || tab != nil || main != nil || !others.isEmpty }
}

extension Part {
  var taps: [PageInput] {
    switch self {
    case .heading, .words, .note, .timeBar, .chart, .countdown, .appNames, .framed, .preview,
      .dayBar, .widget, .listening, .progress, .steps, .bullets, .linkPreview:
      []
    case .warning(_, _, let action): action.map { $0.enabled ? [.tap($0.id)] : [] } ?? []
    case .timePicker(let id, _, let value): [.time(id, value.adding(5))]
    case .dayPicker(let id, _, let value, _): [.day(id, value.addingTimeInterval(24 * 60 * 60))]
    case .shapes(let id, let choices, let chosen):
      choices.filter { $0.id != chosen.rawValue }.map { .choose(id, $0.id) }
    case .frameColors(let id, let colors, let chosen):
      colors.filter { $0.frame != chosen }.map { .choose(id, $0.frame.rawValue) }
    case .group(_, let rows): rows.enumerated().flatMap { $1.taps(at: $0, of: rows.count) }
    case .bigTime(_, _, _, _, let opens): opens.map { [.tap($0)] } ?? []
    case .rows(let rows): rows.enumerated().flatMap { $1.taps(at: $0, of: rows.count) }
    case .choices(let id, let choices, let chosen, let many):
      choices.filter { many || !chosen.contains($0.id) }.map { .choose(id, $0.id) }
    // Choosing what's already chosen changes nothing, and shouldn't.
    case .segments(let id, let choices, let chosen):
      choices.filter { $0.id != chosen }.map { .choose(id, $0.id) }
    case .windows(let id, let windows, let chosen, _):
      windows.filter { $0.id != chosen }.map { .choose(id, $0.id.rawValue) }
    case .card(let card): card.opens.map { [.tap($0)] } ?? []
    case .steppers(let steppers):
      steppers.filter(\.steps).flatMap { [.step($0.id, 1), .step($0.id, -1)] }
    case .field(let id, let value, _, _): [.type(id, value + "Milk"), .type(id, "")]
    case .undo(let id, _, _): [.tap(id)]
    case .friendWindows(let tiles): tiles.map { .tap($0.id.uuidString) }
    case .button(let button): button.enabled ? [.tap(button.id)] : []
    case .dragToLock(let id, _, _): [.tap(id)]
    }
  }
}

extension Row {
  fileprivate func taps(at index: Int, of count: Int) -> [PageInput] {
    var taps: [PageInput] =
      switch end {
      case .nothing: []
      case .toggle(let on): [.toggle(id, !on)]
      case .opens, .tick, .apps, .button: [.tap(id)]
      }
    if mark == .handle, count > 1 { taps.append(.move(id, to: index == 0 ? 1 : 0)) }
    return taps
  }
}
