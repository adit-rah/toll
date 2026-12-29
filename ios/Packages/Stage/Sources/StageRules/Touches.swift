import Foundation
import Promises

/// What was tapped and isn't done yet. Only the very same tap is held back, and only when a second one
/// would cost something. Nothing else ever waits for it: a tap that isn't heard is a broken button.
public struct Underway: Sendable {
  private var running: [(token: Int, input: PageInput, since: Double, isOnce: Bool)] = []
  private var last = 0
  private let origin = ContinuousClock.now
  public init() {}

  /// The buttons that are still at something a second tap would do again. They say so.
  public var atWork: Set<String> {
    Set(running.filter(\.isOnce).compactMap { Controls.id(of: $0.input) })
  }

  /// Nil when it has to be dropped. Otherwise the token to finish it with. The app times a wait with
  /// a clock that only goes forward, so setting the phone's time changes nothing.
  public mutating func start(
    _ input: PageInput, _ steps: [PageStep], at now: ContinuousClock.Instant
  ) -> Int? {
    let passed = origin.duration(to: now).components
    return start(input, steps, seconds: Double(passed.seconds) + Double(passed.attoseconds) / 1e18)
  }

  public mutating func start(_ input: PageInput, _ steps: [PageStep], at now: Date) -> Int? {
    start(input, steps, seconds: now.timeIntervalSinceReferenceDate)
  }

  private mutating func start(
    _ input: PageInput, _ steps: [PageStep], seconds now: Double
  ) -> Int? {
    // A wait that seems to have run backwards holds nothing.
    let isRepeated = running.contains {
      $0.isOnce && $0.input == input && (0..<StageNumbers.sameTapWaits).contains(now - $0.since)
    }
    switch input {
    // Typing, a wheel and iPhone's own answers are never dropped: the last one is the one meant.
    case .type, .time, .day, .answered, .choseApps, .failed, .heard, .leftAlone: break
    case .step, .toggle, .tap, .choose, .move:
      if isRepeated { return nil }
    }
    last += 1
    running.append((last, input, now, steps.isOnce))
    return last
  }

  public mutating func finish(_ token: Int) { running.removeAll { $0.token == token } }

  /// On another page nothing from the one before holds anything back.
  public mutating func forget() { running = [] }
}

/// The app is open and the lock time has come with no lock recorded, as when iPhone never calls the
/// lock's timer. The app has the lock look, as it does when it's opened, so nobody has to tap.
public enum Look {
  public static func again(_ now: Snapshot) -> PageStep? {
    guard now.lock.state == .due, let command = try? OwnCommand("app", "tryAgain") else {
      return nil
    }
    return .send(.own(command))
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

extension PageStep {
  /// Whether it only changes which page is on show. Everything else a tap asked for is done even
  /// after someone has gone elsewhere.
  public var onlyShows: Bool {
    switch self {
    case .go, .back, .close, .fade: true
    case .send, .ask, .chooseApps, .call, .text, .openLink, .share, .listen, .stopListening: false
    }
  }
}
