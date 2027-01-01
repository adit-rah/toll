import Foundation
import Pages
import Promises

extension Page {
  /// Everything someone can do here that ought to change something, except leaving, which the stage
  /// does itself. Choosing what's already chosen isn't one.
  public func taps(at now: Date) -> [PageInput] {
    let buttons = ([corner, main].compactMap { $0 } + others).filter(\.enabled)
    return buttons.map(\.sends) + parts.flatMap { $0.taps(at: now) }
  }

  /// One name for each thing that can be used, from top to bottom.
  func controls(at now: Date) -> [String] {
    var found: [String] = []
    for input in taps(at: now) {
      switch input {
      // A row that's dragged also has its tap, and a stepper has two buttons under one name.
      case .move, .leftAlone, .answered, .choseApps, .failed, .heard: break
      case .step(let id, _):
        if found.last != id { found.append(id) }
      case .type(_, let text) where text.isEmpty: break
      case .choose(let id, let choice): found.append("\(id)/\(choice)")
      case .tap(let id), .toggle(let id, _), .type(let id, _), .time(let id, _),
        .day(let id, _):
        found.append(id)
      }
    }
    return found
  }
}

extension Part {
  fileprivate func taps(at now: Date) -> [PageInput] {
    switch self {
    case .heading, .smallHeading, .words, .done, .note, .factLine, .timeBar, .chart, .countdown,
      .appNames,
      .preview,
      .dayBar, .widget, .listening, .progress, .steps, .bullets, .linkPreview:
      []
    case .framed(_, let hold): hold.map { [$0.sends] } ?? []
    case .warning(_, _, let action): action.map { $0.enabled ? [$0.sends] : [] } ?? []
    case .timePicker(let id, _, let value, let limits):
      // Five minutes later, or earlier where the wheel stops there.
      [
        .spun(
          id, to: value.adding(limits?.nearest(value.adding(5)) == value ? -5 : 5), within: limits)
      ]
    case .dayPicker(let id, _, let value, _): [.day(id, value.addingTimeInterval(24 * 60 * 60))]
    case .shapes(let id, let choices, let chosen):
      choices.filter { $0.id != chosen.rawValue }.map { $0.sends(in: id) }
    case .frameColors(let id, let colors, let chosen):
      colors.filter { $0.frame != chosen }.map { $0.sends(in: id) }
    case .bigTime: sends.map { [$0] } ?? []
    case .rows(let rows), .group(_, let rows):
      rows.enumerated().flatMap { $1.taps(at: $0, of: rows.count) }
    // Choosing what's already chosen changes nothing, and shouldn't.
    case .choices(let id, let choices, let chosen, let many):
      choices.filter { many || !chosen.contains($0.id) }.map { $0.sends(in: id) }
    case .segments(let id, let choices, let chosen):
      choices.filter { $0.id != chosen }.map { $0.sends(in: id) }
    case .windows(let id, let windows, let chosen, _):
      windows.filter { $0.id != chosen }.map { $0.sends(in: id) }
    case .steppers(let steppers):
      steppers.filter(\.steps).flatMap {
        ($0.canLess ? [$0.sends(-1)] : []) + ($0.canMore ? [$0.sends(1)] : [])
      }
    case .field(let id, let value, _, _, _): [.type(id, value + "Milk"), .type(id, "")]
    // Once it has run out it does nothing, and should.
    case .undo(_, _, let until): until > now ? [undoButton].compactMap(\.?.sends) : []
    case .friendWindows(let tiles): tiles.map(\.sends)
    case .button, .pair: buttons.filter(\.enabled).map(\.sends)
    }
  }
}

extension Row {
  fileprivate func taps(at index: Int, of count: Int) -> [PageInput] {
    let moves = mark == .handle && count > 1
    return [sends, moves ? sends(movedTo: index == 0 ? 1 : 0) : nil].compactMap { $0 }
  }
}
