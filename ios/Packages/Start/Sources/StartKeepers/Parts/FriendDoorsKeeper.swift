import Foundation
import FriendsPages
import Pages
import Promises
import Start

/// Friends' pages, asked from outside them: a button on a notification, and the moment apps lock.
@MainActor public final class FriendDoorsKeeper: FriendDoors {
  public var changed: () -> Void = {}

  public init(_ context: PartContext) {}

  public func answer(turnInWith friend: UUID, yes: Bool, _ now: Snapshot) -> [PageStep] {
    FriendPages.answerTurnIn(with: friend, yes: yes, now)
  }
  public func opensAsAppsLock(_ now: Snapshot) -> PageID? { FriendPages.afterLock(now) }

  public func fill(_ snapshot: inout Snapshot) {}
  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? { nil }
  public func forget() async {}
}
