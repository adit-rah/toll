import Foundation
import Promises

// What a touch on each thing sends. The stage sends these and the tests walk the pages by them: were
// it said twice, a test could tap what no finger can, and miss what does nothing on a phone.

extension PageButton {
  public var sends: PageInput { .tap(id) }
}

extension Row {
  /// A switch and a tick say what they'll be. Nil for a row that's only read.
  public var sends: PageInput? {
    switch end {
    case .nothing, .done: nil
    case .toggle(let on), .tick(let on): .toggle(id, !on)
    case .opens, .leaves, .apps, .button: .tap(id)
    }
  }

  /// Dragged by its handle, or moved by VoiceOver.
  public func sends(movedTo place: Int) -> PageInput { .move(id, to: place) }
}

extension Choice {
  /// `list` is the id of what it's chosen from, here and below.
  public func sends(in list: String) -> PageInput { .choose(list, id) }
}

extension WindowChoice {
  public func sends(in list: String) -> PageInput { .choose(list, id.rawValue) }
}

extension FrameColor {
  public func sends(in list: String) -> PageInput { .choose(list, frame.rawValue) }
}

extension FriendTile {
  public var sends: PageInput { .tap(id.uuidString) }
}

extension Stepper {
  /// `by` is -1 or +1.
  public func sends(_ by: Int) -> PageInput { .step(id, by) }
}

extension Part {
  /// Of a large time that opens something.
  public var sends: PageInput? {
    if case .bigTime(_, _, _, _, let opens?) = self { .tap(opens) } else { nil }
  }

  /// "Undo" is drawn as a button.
  public var undoButton: PageButton? {
    if case .undo(let id, let words, _) = self { PageButton(id, words, .quiet) } else { nil }
  }
}

extension PageInput {
  /// A wheel of times came to rest. It never stays past a limit.
  public static func spun(_ id: String, to time: TimeOfDay, within limits: TimeLimits?) -> PageInput
  {
    .time(id, limits?.nearest(time) ?? time)
  }
}
