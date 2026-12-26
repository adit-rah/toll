import Foundation
import Promises
import Testing

@testable import FriendsPages
@testable import Start

/// The app opens and locks while Friends never answers: neither the server, nor the part itself. No
/// request ends here, not even when it's told to.
@Suite(.timeLimit(.minutes(2))) @MainActor struct NeverAnswersTests {
  private let everything: Set<String> = ["/open", "/leave", "/collect", "/close"]

  /// Opening and locking are asked for, and each comes back by itself or the limit ends the test.
  private func opensAndLocks(_ someone: Someone) async {
    await someone.host.refresh()
    #expect(someone.host.isKnown)
    #expect(someone.host.started.lock != nil && someone.host.started.plan != nil)
    #expect(await someone.host.carryOut(.send(.lock(.lockNow(from: .app)))) == nil)
    #expect(someone.now.lock.isLocked)
  }

  @Test func theAppOpensAndLocksWhileTheServerIsSilent() async throws {
    let two = try await TwoFriends()
    two.clock.turn(to: 10, 21)
    two.office.hold(everything)
    defer { two.office.letThrough() }
    let again = Someone(on: two.ada.phone, two.clock)
    await opensAndLocks(again)
    await again.host.fillIn()
    #expect(again.friends.friends.count == 1)
  }

  @Test func theAppOpensAndLocksWhileTheFriendsAreStillRead() async throws {
    let two = try await TwoFriends()
    two.clock.turn(to: 10, 21)
    two.ada.phone.slowFriends.hold()
    defer { two.ada.phone.slowFriends.letGo() }
    let again = Someone(on: two.ada.phone, two.clock)
    await opensAndLocks(again)
    #expect(again.friends.place == .unread && again.friends.friends.isEmpty)
    #expect(await again.send(.startFresh) == false)

    // And from the Home Screen or Siri, on a phone that isn't locked yet.
    let other = Someone(on: PhoneWithFriends(two.office, two.clock), two.clock)
    other.phone.slowFriends.hold()
    defer { other.phone.slowFriends.letGo() }
    #expect(await other.host.carryOut(fromOutside: .lock(.lockNow(from: .widget))) != nil)
    #expect(other.now.lock.isLocked)
  }

  /// A look at the server is under way already, and what's tapped queues up behind it.
  @Test func everyTapComesBackWhileTheServerIsSilent() async throws {
    let two = try await TwoFriends()
    let sam = try two.samAtAdas
    two.office.hold(everything)
    defer { two.office.letThrough() }
    await two.ada.open()

    #expect(await two.ada.send(.send(.bigDay, to: sam)))
    #expect(two.ada.friends.stillSending == [sam])
    let state = FriendPages.State(who: sam, note: .bigDay)
    let title = FriendPages.page(.sentToFriend, state, two.ada.now).title?.plain ?? ""
    #expect(title.hasPrefix("On its way"))

    #expect(await two.ada.send(.pin(sam, true)))
    #expect(await two.ada.send(.takeDown(sam)))
    #expect(two.ada.friends.friends.isEmpty)
  }

  /// The phone locks at the time they agreed, whether or not the friend can be told.
  @Test func aYesLocksThisPhoneBeforeItTellsAnyone() async throws {
    let two = try await TwoFriends()
    let (sam, ada) = (try two.samAtAdas, try two.adaAtSams)
    two.clock.turn(to: 10, 19)
    let at = Clock.at(10, 22, 30)
    #expect(await two.ada.send(.askToTurnIn(at: at, with: sam)))
    await two.sam.open { $0.turnIns.first?.stage == .theyAsk }
    two.office.hold(everything)
    defer { two.office.letThrough() }

    let steps = FriendPages.answerTurnIn(with: ada, yes: true, two.sam.now)
    for step in steps { _ = await two.sam.host.carryOut(step) }
    #expect(two.sam.now.lock.span?.lock == at)
    #expect(two.sam.friends.turnIns.first?.stage == .agreed)
  }

  /// "Turn off" and a link need the server, and say so when it's silent.
  @Test func whatNeedsTheServerEndsByItself() async throws {
    let two = try await TwoFriends()
    two.office.hold(everything)
    defer { two.office.letThrough() }
    #expect(await two.ada.send(.invite("Kim")) == false)
    #expect(two.ada.friends.newLink == .offline)
    #expect(await two.ada.send(.turnOff))
    #expect(two.ada.friends.place == .off && two.ada.friends.friends.isEmpty)
  }
}
