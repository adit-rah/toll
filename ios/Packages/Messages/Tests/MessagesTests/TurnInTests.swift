import Foundation
import Promises
import StandIns
import Testing

@testable import Messages

/// A friend's note offers what the friend's page offers, and no more.
struct TurnInTests {
  private let friend = StandInFriends.some(1)[0]

  private func buttons(_ event: FriendEvent, _ snapshot: Snapshot) throws -> [AppCommand] {
    let note = try #require(messenger().note(for: event, snapshot))
    return note.message.buttons.map(\.command)
  }

  @Test(arguments: [true, false])
  func yesIsThereOnlyWhenItMayBeAccepted(may: Bool) throws {
    let commands = try buttons(.turnIn(friend, at: .init(23), mayAccept: may), rich(.init(19)))
    let yes = AppCommand.friends(.answerTurnIn(with: friend.id, yes: true))
    let no = AppCommand.friends(.answerTurnIn(with: friend.id, yes: false))
    #expect(commands == (may ? [yes, no] : [no]))
  }

  @Test(arguments: [Situation.healthCaution, .troubleSleeping])
  func goToBedOffersNoEarlierLockWhereNoneMayBeOffered(item: Situation) throws {
    let lockNow = AppCommand.lock(.lockNow(from: .friend))
    #expect(try buttons(.goToBed(friend), rich(.init(21))).contains(lockNow))
    let careful = try buttons(.goToBed(friend), rich(.init(21), situation: item))
    #expect(!careful.contains(lockNow))
    #expect(careful.count == 1)
  }
}
