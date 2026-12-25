import Foundation
import Promises

/// One tap, one command: nothing is sent twice while the first is under way. A command that hangs
/// never holds the rest, because what someone needs next may be urgent.
public struct Underway: Sendable {
  private var running: [(token: Int, input: PageInput, since: Date)] = []
  private var last = 0
  public init() {}

  /// Nil when it has to be dropped. Otherwise the token to finish it with.
  public mutating func start(_ input: PageInput, at now: Date) -> Int? {
    func younger(than seconds: Double, _ since: Date) -> Bool {
      now.timeIntervalSince(since) < seconds
    }
    let repeated = running.contains {
      $0.input == input && younger(than: StageNumbers.sameTapWaits, $0.since)
    }
    let crowded = running.contains {
      $0.input.decides && younger(than: StageNumbers.otherTapWaits, $0.since)
    }
    switch input {
    // Typing, a wheel and iPhone's own answers are never dropped: the last one is the one meant.
    case .type, .time, .day, .answered, .leftAlone: break
    case .step, .toggle:
      if repeated { return nil }
    // A button, a choice or a drag also gives whichever of them came just before a moment.
    case .tap, .choose, .move:
      if repeated || crowded { return nil }
    }
    last += 1
    running.append((last, input, now))
    return last
  }

  public mutating func finish(_ token: Int) { running.removeAll { $0.token == token } }

  /// On another page nothing from the one before holds anything back.
  public mutating func forget() { running = [] }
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
