import Foundation
import Promises

/// From "Here's your plan" to "Start" setup holds the lock with a pause. The lock can't tell that one
/// from a pause somebody chose, and only one of them is anybody's wish.
extension Setup {
  /// Nothing locks because setup isn't finished. Nobody paused anything, so no page may say so or offer
  /// to turn the lock back on: only "Start" does that.
  public static func holdsLock(_ now: Snapshot) -> Bool {
    guard case .paused(.chosen, until: nil) = now.lock.state else { return false }
    return isHolding(now)
  }

  /// The page that goes on with it.
  public static func goesOn(_ now: Snapshot) -> PageID { unfinished(now).last ?? .setup }

  private static func isHolding(_ now: Snapshot) -> Bool {
    now.own[.setup].map { $0.holds && !$0.finished } ?? false
  }

  /// Apps and times are there and the lock keeps them, whether "Start" was tapped or they were chosen
  /// on other pages.
  static func hasLock(_ now: Snapshot) -> Bool {
    guard now.usual?.byWeekday.isEmpty == false, canLock(now) else { return false }
    if case .notSetUp = now.lock.state { return false }
    if case .paused = now.lock.state { return !isHolding(now) }
    return true
  }

  /// With a lock that runs there's nothing left to start. What keeps them up is still asked of whoever
  /// hasn't said.
  static func isOver(_ kept: SetupKept, _ now: Snapshot) -> Bool {
    let last = landings.firstIndex(of: .keepsUp) ?? 0
    let reached = landings.firstIndex(of: kept.page) ?? 0
    return hasLock(now) && (kept.answered || reached > last)
  }
}
