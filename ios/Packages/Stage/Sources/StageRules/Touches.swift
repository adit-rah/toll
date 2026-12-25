import Foundation
import Promises

/// One tap, one command. What someone does while the last thing is still being carried out is dropped,
/// so nothing is sent twice.
public struct Underway: Sendable {
  private var running: [PageInput] = []
  public init() {}

  /// False when it has to be dropped.
  public mutating func start(_ input: PageInput) -> Bool {
    switch input {
    // Typing, a wheel and iPhone's own answers are never dropped: the last one is the one meant.
    case .type, .time, .day, .answered, .leftAlone: break
    case .step, .toggle:
      if running.contains(input) { return false }
    // A button, a choice or a drag waits for whichever of them came first.
    case .tap, .choose, .move:
      if running.contains(where: \.decides) { return false }
    }
    running.append(input)
    return true
  }

  public mutating func finish(_ input: PageInput) {
    if let index = running.firstIndex(of: input) { running.remove(at: index) }
  }
}

extension PageInput {
  fileprivate var decides: Bool {
    switch self {
    case .tap, .choose, .move: true
    default: false
    }
  }
}

/// How long the stage may sleep before the page on show has to be drawn again.
public enum Wake {
  public static func after(_ page: Page?, _ now: Date) -> Double {
    var wait = page?.everySecond == true ? 1 : StageNumbers.redraw
    for part in page?.parts ?? [] {
      let until: Date? =
        switch part {
        case .countdown(_, let date), .undo(_, _, let date): date
        default: nil
        }
      // To the second it ends, so an Undo never stays past its time.
      if let until, until > now { wait = min(wait, 1, until.timeIntervalSince(now)) }
    }
    return wait
  }
}

/// What a page's picture may be between the lock and the unlock: nothing that lights the room.
public enum NightPicture {
  /// A picture of another hour gives way to their own window as it is now.
  public static func shown(_ picture: Page.Picture?, night: Bool) -> Page.Picture? {
    if night, case .window = picture { return nil }
    return picture
  }

  /// A friend's window stays, and is shaded when their side of it is light.
  public static func isShaded(_ picture: Page.Picture?, night: Bool) -> Bool {
    guard night, case .friend(let window) = picture else { return false }
    return window.hour != .night
  }
}
