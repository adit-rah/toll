import Foundation
import Pages
import Promises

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
