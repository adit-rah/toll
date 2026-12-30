import Foundation
import Pages
import Promises

/// What the rest of the app asks Friends: a tap on a notification, and what opens after a lock. The
/// pages follow the same rules, so neither can allow what the other refuses.
extension FriendPages {
  /// Whether one tap would lock apps now, for whoever says that a friend said "Go to bed".
  public static func mayLockNow(forAFriend now: Snapshot) -> Bool { now.mayLockForAFriend }

  /// Whether a yes to this friend would lock apps when it says. Someone with a health answer or
  /// trouble sleeping is never offered an earlier lock, and nobody one the lock would refuse.
  public static func mayAcceptTurnIn(with friend: UUID, _ now: Snapshot) -> Bool {
    now.friendsNow.mayWrite && ask(from: friend, now).map { now.mayTurnIn(at: $0.at) } ?? false
  }

  /// What "Yes" or "Not tonight" does, wherever it was tapped. A yes locks this phone too. One that
  /// can't be kept opens the page that says why, and the friend is told nothing. The lock comes first:
  /// it waits for no server.
  public static func answerTurnIn(with friend: UUID, yes: Bool, _ now: Snapshot) -> [PageStep] {
    guard let ask = ask(from: friend, now) else { return yes ? [.go(.turnInAsk)] : [] }
    guard yes else { return [.send(.friends(.answerTurnIn(with: friend, yes: false)))] }
    guard mayAcceptTurnIn(with: friend, now) else { return [.go(.turnInAsk)] }
    return [
      .send(.lock(.turnIn(ask.at, with: friend))),
      .send(.friends(.answerTurnIn(with: friend, yes: true))),
    ]
  }

  /// What opens as apps lock with the app on screen. Nil leaves whatever is there. A lock that came
  /// at another time than the one agreed is an ordinary one.
  public static func afterLock(_ now: Snapshot) -> PageID? {
    guard now.lock.isLocked else { return nil }
    if now.turnedInWith != nil { return .turnedIn }
    return toWish(State(), now).isEmpty ? nil : .sayGoodnight
  }

  private static func ask(from friend: UUID, _ now: Snapshot) -> FriendsNow.TurnIn? {
    now.friendsNow.turnIns.first { $0.friend == friend && $0.stage == .theyAsk }
  }
}
