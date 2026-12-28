import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

struct MeetingTests {
  @Test func aLinkHangsAWindowOnBothPhones() async throws {
    let two = try await Pair()
    let (sam, ada) = (try two.ada.friend(), try two.sam.friend())
    #expect(sam.name == "Samwise" && sam.look == sea && sam.timeZone == "America/Toronto")
    #expect(ada.name == "Adaline" && ada.look == rooftops)
    #expect(two.ada.now.justHung == [sam.id] && two.sam.now.justHung == [ada.id])
    // Sam's waits for noon: that it came would say that Ada was up.
    #expect(two.ada.now.mayChooseWindow && !two.sam.now.mayChooseWindow)
    #expect(two.ada.now.invited.isEmpty)
    // The link's pass is theirs from here, so nothing has to be said back.
    let given = try #require(two.ada.circle.people.first?.myPass)
    #expect(two.sam.circle.people.first?.theirPass == given)
    #expect(two.ada.letters.state.withLock { $0.refused.isEmpty } && two.ada.letters.sent.isEmpty)
    #expect(two.ada.circle.toRefuse.isEmpty)
    two.clock.now = at(11, 12)
    #expect(two.sam.now.mayChooseWindow)
  }

  /// Only the first friend brings one more window.
  @Test func theSecondFriendBringsNoWindow() async throws {
    let two = try await Pair()
    await two.ada.tap(.choseWindow)
    await two.ada.tap(.sawHung(try two.ada.friend().id))
    let noor = Phone(two.office, two.clock, zone: "Europe/London")
    try await Pair.hang(two.ada, noor, "Noor", "Adaline")
    #expect(two.ada.now.friends.count == 2 && !two.ada.now.mayChooseWindow)
    #expect(two.ada.now.justHung == [try two.ada.friend("Noor").id])
  }

  @Test func aLinkIsAnsweredOnce() async throws {
    let two = try await Pair(hung: false)
    guard case .link(let link) = await two.ada.desk.invite("Sam", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    let stranger = Phone(two.office, two.clock)
    await two.sam.tap(.acceptInvitation(link, named: "A", sea))
    await two.ada.look()
    await stranger.tap(.acceptInvitation(link, named: "A", sea))
    await two.ada.look()
    #expect(two.ada.now.friends.count == 1)
    // Nobody ever writes back, and the window stays: a friend who has tapped nothing looks the same.
    two.clock.now = at(21, 12)
    #expect(stranger.now.friends.count == 1 && stranger.now.unanswered.isEmpty)
  }

  @Test func bothAnsweringEachOthersLinksIsOneFriend() async throws {
    let two = try await Pair(hung: false)
    await two.sam.tap(.setLook(sea))
    await two.sam.tap(.begin)
    guard case .link(let mine) = await two.ada.desk.invite("Sam", at: two.clock.now),
      case .link(let theirs) = await two.sam.desk.invite("Ada", at: two.clock.now)
    else {
      Issue.record("no link")
      return
    }
    await two.sam.tap(.acceptInvitation(mine, named: "Ada", sea))
    await two.ada.tap(.acceptInvitation(theirs, named: "Sam", rooftops))
    for _ in 0..<3 { await two.both() }
    #expect(two.ada.now.friends.count == 1 && two.sam.now.friends.count == 1)
    #expect(await two.ada.tap(.send(.talkTomorrow, to: try two.ada.friend().id)))
    await two.sam.look()
    #expect(two.sam.now.notes.values.first == .talkTomorrow)
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    await two.ada.look()
    #expect(two.ada.now.notes.values.first == .bigDay)
  }

  @Test func theirOwnLinkIsNoFriend() async throws {
    let two = try await Pair(hung: false)
    guard case .link(let link) = await two.ada.desk.invite("Sam", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    #expect(await !two.ada.tap(.acceptInvitation(link, named: "Me", sea)))
    #expect(two.ada.now.friends.isEmpty && two.ada.now.settings.look == rooftops)
  }

  @Test func twentyIsFullWithLinksCounted() async throws {
    let two = try await Pair(hung: false)
    for n in 0..<20 {
      guard case .link = await two.ada.desk.invite("\(n)", at: two.clock.now) else {
        Issue.record("no link \(n)")
        return
      }
    }
    #expect(two.ada.now.isFull)
    #expect(await two.ada.desk.invite("One more", at: two.clock.now) == .full)
    let first = try #require(two.ada.now.invited.first)
    await two.ada.tap(.endInvitation(first.id))
    #expect(!two.ada.now.isFull && two.ada.now.invited.count == 19)
    two.clock.now = at(18, 12)
    #expect(two.ada.now.invited.allSatisfy(\.hasEnded) && !two.ada.now.isFull)
  }

  /// The phone dies after any write and any call. When the app opens again it all still comes right.
  @Test(arguments: 0..<30)
  func stoppedAnywhereTheyStillMeet(calls: Int) async throws {
    for dies in [true, false] {
      let two = try await Pair(hung: false)
      guard case .link(let link) = await two.ada.desk.invite("Sam", at: two.clock.now) else {
        Issue.record("no link")
        return
      }
      for phone in [two.sam, two.ada] {
        if dies {
          phone.letters.state.withLock { $0.callsLeft = calls }
        } else {
          phone.store.state.withLock { $0.writesLeft = calls }
        }
      }
      await two.sam.tap(.acceptInvitation(link, named: "Ada", sea))
      await two.both()
      for phone in [two.sam, two.ada] {
        phone.letters.state.withLock { $0.callsLeft = nil }
        phone.store.state.withLock { $0.writesLeft = nil }
        phone.restart()
      }
      if two.sam.now.friends.isEmpty {
        await two.sam.tap(.acceptInvitation(link, named: "Ada", sea))
      }
      // The page that's still looking asks again when it opens.
      if two.sam.now.place == .looking { await two.sam.tap(.begin) }
      // An answer that didn't go is taken along by the next thing they send.
      await two.sam.write(.talkTomorrow)
      for _ in 0..<3 { await two.both() }
      #expect(two.ada.now.friends.map(\.name) == ["Sam"], "\(calls) \(dies)")
      #expect(await two.ada.tap(.send(.bigDay, to: try two.ada.friend().id)))
      #expect(await two.sam.tap(.send(.sleepIn, to: try two.sam.friend().id)))
      await two.both()
      #expect(two.sam.now.notes.values.first == .bigDay, "\(calls) \(dies)")
      #expect(two.ada.now.notes.values.first == .sleepIn, "\(calls) \(dies)")
    }
  }

  /// Hung in the night, it goes with the first thing they send by day, and never by itself.
  @Test func aWindowHungAtNightGoesAfterNoon() async throws {
    let two = try await Pair(hung: false)
    guard case .link(let link) = await two.ada.desk.invite("Sam", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    await two.sam.tap(.setLook(sea))
    await two.sam.tap(.begin)
    two.clock.now = at(11, 1)
    #expect(await two.sam.tap(.acceptInvitation(link, named: "Ada", sea)))
    #expect(two.sam.now.friends.count == 1)
    for hour in [1, 5, 6, 9, 11] {
      two.clock.now = at(11, hour, 30)
      await two.both()
      #expect(two.sam.letters.sent.isEmpty && two.ada.now.friends.isEmpty)
    }
    two.clock.now = at(11, 12)
    await two.both()
    #expect(two.sam.letters.sent.isEmpty && two.ada.now.friends.isEmpty)
    await two.sam.write()
    await two.ada.look()
    #expect(two.ada.now.friends.count == 1)
  }

  @Test func aPageIsToldWhatBecameOfALink() async throws {
    let two = try await Pair(hung: false)
    #expect(await two.ada.tap(.invite("  Sam   the  second ")))
    guard case .link(let link) = two.ada.now.newLink else {
      Issue.record("no link")
      return
    }
    let invited = try #require(two.ada.now.invited.first)
    #expect(invited.link == link && invited.name == "Sam the second")
    await two.ada.tap(.doneWithLink)
    #expect(two.ada.now.newLink == nil && two.ada.now.invited.count == 1)

    await two.ada.tap(.openLink(link))
    #expect(two.ada.now.joining == .ownLink)
    await two.sam.tap(.openLink(link))
    #expect(
      two.sam.now.joining
        == .window(link, FriendWindow(look: rooftops, hour: .day, lightIsOn: true)))
    #expect(two.sam.now.place == .off)
    await two.sam.tap(.acceptInvitation(link, named: "Ada", sea))
    #expect(two.sam.now.joining == nil)
    await two.sam.tap(.openLink(link))
    #expect(two.sam.now.joining == .alreadyFriends(try two.sam.friend().id))
    if let other = URL(string: "https://example.com/w") { await two.sam.tap(.openLink(other)) }
    #expect(two.sam.now.joining == .notALink)
    await two.ada.tap(.endInvitation(invited.id))
    #expect(two.ada.now.invited.isEmpty)
  }
}
