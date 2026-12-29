import Foundation
import FriendsPages
import Promises
import Testing

@testable import Start

/// Friends over the app's own host, from an invitation to deleting everything, with a made-up server.
@Suite(.timeLimit(.minutes(1))) @MainActor struct WholeWayTests {
  @Test func aLinkHangsAWindowAtEachOfThem() async throws {
    let two = try await TwoFriends()
    #expect(two.ada.friends.friends.map(\.name) == ["Samwise"])
    #expect(two.sam.friends.friends.map(\.name) == ["Adaline"])
    #expect(two.ada.friends.friends.first?.look == sea)
    #expect(two.sam.friends.friends.first?.look == rooftops)
    #expect(two.office.boxes == 2)
  }

  /// A new window shows from the next night on: at once, it would say that they were up just then.
  @Test func aNoteAndANewWindowGetThere() async throws {
    let two = try await TwoFriends()
    let (sam, ada) = (try two.samAtAdas, try two.adaAtSams)
    #expect(await two.ada.send(.send(.bigDay, to: sam)))
    await two.sam.open { $0.notes[ada] == .bigDay }

    let new = WindowLook(window: .plainSky, shape: .round, frame: .red)
    #expect(await two.ada.send(.setLook(new)))
    for _ in 0..<5 { await two.sam.open() }
    #expect(two.sam.friends.windows[ada]?.look == rooftops)
    // It's held until 6 pm, and from there it waits for a noon like any change.
    two.clock.turn(to: 10, 19)
    for _ in 0..<3 { await two.sam.open() }
    two.clock.turn(to: 11, 13)
    await two.sam.open { $0.windows[ada]?.look == new }
  }

  /// One asks from the page, the other says yes, and each phone locks by itself.
  @Test func theyTurnInTogether() async throws {
    let two = try await TwoFriends()
    let (sam, ada) = (try two.samAtAdas, try two.adaAtSams)
    two.clock.turn(to: 10, 19)
    await two.ada.open()
    let at = Clock.at(10, 22, 30)
    #expect(await two.ada.send(.askToTurnIn(at: at, with: sam)))
    await two.sam.open { $0.turnIns.first?.stage == .theyAsk }

    #expect(FriendPages.mayAcceptTurnIn(with: ada, two.sam.now))
    await two.sam.tap(.tap("yes"), on: .turnInAsk)
    #expect(two.sam.now.lock.span?.lock == at)
    await two.ada.open { $0.turnIns.first?.stage == .agreed }
  }

  @Test func aGiftGetsThereAndIsKeptWhenTheFriendIsRemoved() async throws {
    let two = try await TwoFriends()
    let (sam, ada) = (try two.samAtAdas, try two.adaAtSams)
    let receipt = Data([1, 2, 3])
    #expect(await two.ada.send(.give(.plainSky, receipt: receipt, to: sam)))
    await two.sam.open { $0.gifts.map(\.receipt) == [receipt] }

    #expect(await two.sam.send(.takeDown(ada)))
    #expect(two.sam.friends.friends.isEmpty)
    #expect(two.sam.friends.allGifts.map(\.window) == [.plainSky])
  }

  /// Whoever was removed isn't told: their page goes on as it was, and what they send ends nowhere.
  @Test func removingSomeoneIsToldToNobody() async throws {
    let two = try await TwoFriends()
    let (sam, ada) = (try two.samAtAdas, try two.adaAtSams)
    #expect(await two.sam.send(.takeDown(ada)))
    let before = two.ada.friends.friends
    #expect(await two.ada.send(.send(.bigDay, to: sam)))
    await two.ada.open()
    #expect(two.ada.friends.friends == before)
    #expect(!two.ada.friends.isOffline)
    for _ in 0..<3 { await two.sam.open() }
    #expect(two.sam.friends.friends.isEmpty && two.sam.friends.notes.isEmpty)
  }

  @Test func withNoInternetANoteWaitsAndNothingSaysItWent() async throws {
    let two = try await TwoFriends()
    let (sam, ada) = (try two.samAtAdas, try two.adaAtSams)
    two.office.connect(false)
    #expect(await two.ada.send(.send(.bigDay, to: sam)))
    #expect(two.ada.friends.isOffline || two.ada.friends.stillSending == [sam])
    await two.ada.open { $0.isOffline }
    two.office.connect(true)
    // Coming back online, it goes to be held until noon or 6 pm, which says nothing of when.
    for _ in 0..<3 { await two.ada.open() }
    for _ in 0..<3 { await two.sam.open() }
    #expect(two.sam.friends.notes.isEmpty)
    #expect(await two.ada.send(.send(.talkTomorrow, to: sam)))
    await two.ada.open { !$0.isOffline }
    await two.sam.open { $0.notes[ada] == .talkTomorrow }
  }
}
