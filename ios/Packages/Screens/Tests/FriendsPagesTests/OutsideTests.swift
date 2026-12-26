import Foundation
import Promises
import Testing

@testable import FriendsPages

/// What the rest of the app asks Friends.
@Suite struct OutsideTests {
  /// From a notification it does what it does on the page.
  @Test func aYesFromAnywhereLocksThisPhoneTooOrOpensThePageThatSaysWhy() {
    let ask = at(21, 45) { $0.turnIns = [.init(friend: id(0), at: clock(23), stage: .theyAsk)] }
    #expect(FriendPages.mayAcceptTurnIn(with: id(0), ask))
    #expect(!FriendPages.mayAcceptTurnIn(with: id(1), ask))
    #expect(
      FriendPages.answerTurnIn(with: id(0), yes: true, ask) == [
        .send(.friends(.answerTurnIn(with: id(0), yes: true))),
        .send(.lock(.turnIn(clock(23), with: id(0)))),
      ])
    #expect(
      FriendPages.answerTurnIn(with: id(0), yes: false, ask) == [
        .send(.friends(.answerTurnIn(with: id(0), yes: false)))
      ])
    for care in [Situation.healthCaution, .troubleSleeping] {
      var careful = ask
      careful.situation = care
      #expect(!FriendPages.mayAcceptTurnIn(with: id(0), careful))
      #expect(FriendPages.answerTurnIn(with: id(0), yes: true, careful) == [.go(.turnInAsk)])
      #expect(tap(.tap("yes"), on: .turnInAsk, careful) == [])
    }
  }

  @Test func whatOpensAfterALock() {
    func locked(_ tonight: Changed? = nil, _ edit: (inout FriendsNow) -> Void = { _ in })
      -> Snapshot
    {
      var now = at(23, 10, edit)
      let span = Span(lock: clock(23, 10), unlock: clock(23, 10).addingTimeInterval(28800))
      now.lock = LockStatus(
        .locked(Locked(since: clock(23, 10))), span: span, apps: 6,
        unlocksLeft: 3, version: 1, tonight: tonight)
      return now
    }
    #expect(FriendPages.afterLock(at(23)) == nil)
    #expect(FriendPages.afterLock(locked { $0.settings.goodnight = .never }) == nil)
    #expect(FriendPages.afterLock(locked { $0.settings.goodnight = .whenITap }) == .sayGoodnight)
    let agreed = FriendsNow.TurnIn(friend: id(0), at: clock(23, 10), stage: .agreed)
    #expect(
      FriendPages.afterLock(locked(.turnIn(with: id(0))) { $0.turnIns = [agreed] }) == .turnedIn)
    // Locked by hand at another time, or only asked: nothing says they turned in together.
    let other = FriendsNow.TurnIn(friend: id(0), at: clock(23, 40), stage: .agreed)
    let asked = FriendsNow.TurnIn(friend: id(0), at: clock(23, 10), stage: .asked)
    for ask in [other, asked] {
      #expect(
        FriendPages.afterLock(locked(.turnIn(with: id(0))) { $0.turnIns = [ask] }) != .turnedIn)
    }
  }

  /// A friend's offer is still an offer of an earlier lock.
  @Test func goToBedOffersNoLockToSomeoneToTakeCareWith() {
    var now = at(21, 45) { $0.goToBed = [id(0)] }
    #expect(draw(.goToBed, now).buttons.contains("Lock apps now"))
    now.situation = .healthCaution
    #expect(draw(.goToBed, now).buttons == ["Close"])
    #expect(draw(.goToBed, now).lead?.plain == "Your apps lock at 11:10 pm tonight.")
    #expect(
      !tap(.tap("lock"), on: .goToBed, now).contains(.send(.lock(.lockNow(from: .friend)))))
  }

  @Test func aGiftGoesUpOnceItCountsAsTheirs() {
    let lake = WindowID(rawValue: "lake")
    var now = at(18, 20) { $0.gifts = [.init(id: "g", friend: id(0), window: lake)] }
    #expect(draw(.givenToYou, now).main?.enabled == false)
    #expect(tap(.tap("hang-gift"), on: .givenToYou, now) == [])
    now.facts[.ownWindows] = Fact([OwnWindow(lake, from: .gift)], source: .told, asOf: now.now)
    #expect(draw(.givenToYou, now).main?.enabled == true)
    #expect(
      tap(.tap("hang-gift"), on: .givenToYou, now) == [
        .send(.window(.use(lake))), .send(.friends(.doneWithPresent("g"))), .close,
      ])
  }

  @Test func aGiftSavedForLaterIsAmongTheWindows() {
    let lake = WindowID(rawValue: "lake")
    let now = at(18, 20) { $0.gifts = [.init(id: "g", friend: id(0), window: lake)] }
    #expect(
      tap(.tap("save-gift"), on: .givenToYou, now) == [
        .send(.friends(.doneWithPresent("g"))), .close, .go(PageID("windows")),
      ])
  }
}
