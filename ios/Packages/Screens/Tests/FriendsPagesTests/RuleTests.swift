import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import FriendsPages

@Suite struct RuleTests {
  @Test func nothingIsWrongOnAnyPage() {
    let robot = Robot(FriendPages.self)
    #expect(robot.faults == [])
    #expect(robot.opens.map(\.rawValue).sorted() == ["friendsFull", "invite", "yourWindow"])
  }

  /// With something of every kind waiting, at every hour and in every state of the lock.
  @Test func nothingIsWrongWithEverythingWaiting() {
    let lake = WindowID(rawValue: "lake")
    let busy = Moments.all.map { moment -> Snapshot in
      var now = moment
      let ids = now.friendsNow.friends.map(\.id)
      guard let first = ids.first, let last = ids.last else { return now }
      now.friendsNow.goToBed = [first]
      now.friendsNow.notes[first] = .bigDay
      now.friendsNow.notes[last] = .goodnight
      now.friendsNow.lent = .init(id: "l", friend: first, window: lake)
      now.friendsNow.gifts = [.init(id: "g", friend: last, window: lake)]
      now.friendsNow.turnIns = [
        .init(friend: first, at: now.now.addingTimeInterval(1800), stage: .theyAsk),
        .init(friend: last, at: now.now.addingTimeInterval(2400), stage: .agreed),
      ]
      now.friendsNow.unanswered = [.init(id: "u", name: "", hasEnded: true)]
      now.friendsNow.friends[0].isQuiet = ids.count > 2
      now.facts[.ownWindows] = Fact([OwnWindow(lake, from: .nights)], source: .told, asOf: now.now)
      now.facts[.giftPrices] = Fact(
        [WindowPrice(lake, price: "$1.99")], source: .told, asOf: now.now)
      return now
    }
    #expect(Robot(FriendPages.self, at: busy).faults == [])
    let lost = busy.map { moment -> Snapshot in
      var now = moment
      now.friendsNow.toCheck = now.friendsNow.friends
      now.friendsNow.friends = []
      now.friendsNow.wantsBack = [.init(id: "b", name: "Kim", hasEnded: true)]
      return now
    }
    #expect(Robot(FriendPages.self, at: lost).faults == [])
  }

  /// Only the four taps that say so lock anything, whatever has come from a friend.
  @Test func onlyATapThatSaysSoLocks() {
    let now = at(21, 45) {
      $0.goToBed = [id(0)]
      $0.turnIns = [.init(friend: id(0), at: clock(23), stage: .theyAsk)]
    }
    #expect(
      tap(.tap("lock"), on: .goToBed, now) == [
        .send(.lock(.lockNow(from: .friend))), .send(.friends(.doneWithGoToBed(id(0)))),
        .go(.sayGoodnight),
      ])
    #expect(
      tap(.tap("not-yet"), on: .goToBed, now) == [
        .send(.friends(.doneWithGoToBed(id(0)))), .close,
      ])
    #expect(
      tap(.tap("yes"), on: .turnInAsk, now) == [
        .send(.lock(.turnIn(clock(23), with: id(0)))),
        .send(.friends(.answerTurnIn(with: id(0), yes: true))), .close,
      ])
    #expect(
      tap(.tap("not-tonight"), on: .turnInAsk, now) == [
        .send(.friends(.answerTurnIn(with: id(0), yes: false))), .close,
      ])
    for page in FriendPages.pages {
      #expect(tap(.leftAlone, on: page, now) == [])
    }
  }

  @Test func askingLocksThisPhoneToo() {
    let now = at(18, 20)
    var state = FriendPages.State(who: id(0))
    // Their own time is ready, so an earlier one is always their own choice.
    #expect(FriendPages.chosenTime(state, now) == clock(23, 10))
    state.time = clock(23)
    #expect(
      FriendPages.tap(.tap("ask"), on: .turnInTogether, &state, now) == [
        .send(.lock(.turnIn(clock(23), with: id(0)))),
        .send(.friends(.askToTurnIn(at: clock(23), with: id(0)))),
      ])
  }

  /// A yes given somewhere else, or a lock that was changed since, still needs one tap here.
  @Test func anAgreedTimeThisPhoneDoesntKeepSaysSo() {
    let now = at(21, 45) { $0.turnIns = [.init(friend: id(0), at: clock(23), stage: .agreed)] }
    #expect(draw(.turnInTogether, now).buttons == ["Lock my apps at 11:00 pm"])
    #expect(
      tap(.tap("lock-then"), on: .turnInTogether, now) == [
        .send(.lock(.turnIn(clock(23), with: id(0))))
      ])
  }

  /// Nobody's apps can lock hours before they usually do, so nothing says they would.
  @Test func anAskTheLockWouldRefuseCantBeAccepted() {
    let now = at(13) { $0.turnIns = [.init(friend: id(0), at: clock(14), stage: .theyAsk)] }
    #expect(draw(.turnInAsk, now).buttons == ["Not tonight"])
    #expect(draw(.turnInAsk, now).lead?.plain == "Your apps lock at 11:10 pm tonight.")
    let later = at(21) { $0.turnIns = [.init(friend: id(0), at: clock(23, 30), stage: .theyAsk)] }
    #expect(
      draw(.turnInAsk, later).lead?.plain
        == "Your apps lock at 11:10 pm either way, because that comes first.")
  }

  @Test(arguments: [Situation.healthCaution, .troubleSleeping])
  func someoneToTakeCareWithIsOfferedNoEarlierLock(_ situation: Situation) {
    for stage in [FriendsNow.TurnIn.Stage.theyAsk, .agreed, .notTonight, .asked] {
      var now = at(18, 20) { $0.turnIns = [.init(friend: id(0), at: clock(23), stage: stage)] }
      now.situation = situation
      #expect(now.turnInTimes == [clock(23, 10)])
      #expect(!now.mayTurnIn(at: clock(23)))
      #expect(now.mayTurnIn(at: clock(23, 30)))
      #expect(!draw(.turnInAsk, now).buttons.contains("Yes"))
      #expect(!draw(.turnInTogether, now).buttons.contains("Lock my apps at 11:00 pm"))
      let steps =
        tap(.tap("yes"), on: .turnInAsk, now) + tap(.tap("lock-then"), on: .turnInTogether, now)
      #expect(!steps.contains(.send(.lock(.turnIn(clock(23), with: id(0))))))
    }
  }

  /// Turning in is only ever earlier.
  @Test func noTimeAfterTheirOwnLockIsOffered() {
    for hour in 12..<24 {
      let now = at(hour)
      for time in now.turnInTimes {
        #expect(time > now.now && time <= (now.lockToCome ?? .distantPast))
      }
    }
    #expect(at(23, 5).turnInTimes.isEmpty)
  }

  /// No page may be told apart by whether a friend answered, opened something or is up.
  @Test func anAskWithNoAnswerSaysNothingAboutThem() {
    let now = at(18, 20) { $0.turnIns = [.init(friend: id(0), at: clock(23), stage: .asked)] }
    #expect(
      draw(.turnInTogether, now).said == [
        "Turn in together", "You asked Sam about 11:00 pm. Your apps lock then, tonight only.",
        "Ask about another time",
      ])
    #expect(!draw(.friends, now).said.joined().contains("asked"))
  }

  @Test func nothingSaysSentBeforeItHasGone() {
    let state = FriendPages.State(who: id(0), note: .bigDay)
    func title(_ edit: (inout FriendsNow) -> Void) -> String? {
      draw(.sentToFriend, at(18, 20, edit), state).title?.plain
    }
    #expect(title { $0.said = [id(0): [.bigDay]] } == "Sent to Sam.")
    #expect(title { _ in } == "On its way to Sam.")
    #expect(
      title {
        $0.said = [id(0): [.bigDay]]
        $0.stillSending = [id(0)]
      } == "On its way to Sam.")
    #expect(
      title {
        $0.said = [id(0): [.bigDay]]
        $0.isOffline = true
      } == "On its way to Sam.")
    #expect(title { $0.wasNotSaved = true } == "This wasn’t sent.")
    #expect(title { $0.mayWrite = false } == "This wasn’t sent.")
  }

  /// It's still evening for them after this phone's midnight, and nothing can go.
  @Test func nothingIsOfferedBetweenMidnightAndFive() {
    let now = at(1, 14, state: .open)
    #expect(draw(.oneFriend, now).said.contains("More for Sam"))
    #expect(draw(.oneFriend, now).buttons.isEmpty)
    #expect(draw(.moreForFriend, now).said.contains("You can send notes again at 5:00 am."))
    #expect(draw(.sayGoodnight, now).buttons.isEmpty)
  }

  @Test func goodnightIsOnlyOfferedToThoseWhoTapIt() {
    let now = at(23, 11, state: locked(from: clock(23, 11))) { $0.settings.goodnight = .never }
    #expect(draw(.sayGoodnight, now).buttons.isEmpty)
    let said = at(23, 11, state: locked(from: clock(23, 11))) {
      $0.said = [id(0): [.goodnight]]
      $0.friends[1].isQuiet = true
    }
    #expect(draw(.sayGoodnight, said).buttons.first == "Say goodnight to Leo")
    #expect(
      tap(.tap("wish-all"), on: .sayGoodnight, said) == [
        .send(.friends(.send(.goodnight, to: id(2)))),
        .send(.friends(.send(.goodnight, to: id(3)))), .close,
      ])
  }

  @Test func someoneQuietGetsNothing() {
    let now = at(21, 45) { $0.friends[0].isQuiet = true }
    #expect(draw(.oneFriend, now).said.contains("More for Sam"))
    #expect(draw(.oneFriend, now).buttons == ["Let notes pass again"])
    #expect(
      draw(.moreForFriend, now).said == ["More for Sam", "Settings for Sam"])
    #expect(!draw(.stopWithFriend, now).said.contains("Go quiet"))
  }

  @Test func aLostListIsLookedAtOneByOne() {
    let now = at(18, 20) {
      $0.toCheck = $0.friends
      $0.friends = []
    }
    let page = draw(.friends, now, .init(name: "Sam"))
    #expect(page.said.first == "Keep this window?" && page.corner == nil)
    #expect(page.buttons == ["Keep it", "Take it down"])
    #expect(
      tap(.tap("keep"), on: .friends, now, .init(name: "Sam")) == [
        .send(.friends(.keep(id(0), named: "Sam")))
      ])
    #expect(tap(.tap("down"), on: .friends, now) == [.send(.friends(.takeDown(id(0))))])
  }

  /// No name was typed: "Friend" by itself, and "your friend" in a sentence.
  @Test(arguments: ["", "Friend"])
  func aFriendWithNoName(_ name: String) {
    let now = at(22, 42) {
      $0.friends[0].name = name
      $0.goToBed = [id(0)]
    }
    #expect(draw(.goToBed, now).title?.plain == "Your friend says go to bed.")
    #expect(draw(.oneFriend, now).title?.plain == "Friend")
    #expect(draw(.moreForFriend, now).title?.plain == "More for your friend")
  }

  /// Someone who doesn't share their clock isn't given one.
  @Test func anUnknownHourIsntSaid() {
    let now = at(21, 45) {
      $0.friends = $0.friends.map {
        Friend(id: $0.id, name: $0.name, look: $0.look, timeZone: nil, since: $0.since)
      }
    }
    #expect(!draw(.friends, now).said.contains { $0.contains("there") })
    #expect(draw(.oneFriend, now).lead == nil)
  }

  @Test func helpIsThereAtAnyHour() {
    let day = draw(.stayingSafe, at(12)).said
    #expect(draw(.stayingSafe, at(1, 14, state: locked(from: clock(1, 14)))).said == day)
    #expect(tap(.tap("us"), on: .stayingSafe, at(12)) == [.call("1-800-799-7233")])
    #expect(tap(.tap("us-text"), on: .stayingSafe, at(12)) == [.text("88788")])
  }

  @Test func ownOrder() {
    #expect(
      tap(.move("pin-\(id(2).uuidString)", to: 0), on: .whoShowsFirst, at(12)) == [
        .send(.friends(.showFirst(.myOrder([id(2), id(0), id(1), id(3)]))))
      ])
  }
}
