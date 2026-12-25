import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

struct MeetingTests {
  @Test func aLinkHangsAWindowOnBothPhones() async throws {
    let two = try await Pair()
    let (sam, adit) = (try two.adit.friend(), try two.sam.friend())
    #expect(sam.name == "Samwise" && sam.look == sea && sam.timeZone == "America/Toronto")
    #expect(adit.name == "Aditya" && adit.look == rooftops)
    #expect(two.adit.now.justHung == [sam.id] && two.sam.now.justHung == [adit.id])
    // Sam's waits for noon: that it came would say that Adit was up.
    #expect(two.adit.now.mayChooseWindow && !two.sam.now.mayChooseWindow)
    #expect(two.adit.now.invited.isEmpty)
    // Each writes with a pass of their own, and the link's is used up.
    let given = try #require(two.adit.circle.people.first?.myPass)
    #expect(two.sam.circle.people.first?.theirPass == given)
    #expect(two.adit.letters.state.withLock { $0.refused.count } == 1)
    #expect(two.adit.circle.toRefuse.isEmpty)
    two.clock.now = at(11, 12)
    #expect(two.sam.now.mayChooseWindow)
  }

  /// Only the first friend brings one more window.
  @Test func theSecondFriendBringsNoWindow() async throws {
    let two = try await Pair()
    await two.adit.tap(.choseWindow)
    await two.adit.tap(.sawHung(try two.adit.friend().id))
    let noor = Phone(two.office, two.clock, zone: "Europe/London")
    try await Pair.hang(two.adit, noor, "Noor", "Aditya")
    #expect(two.adit.now.friends.count == 2 && !two.adit.now.mayChooseWindow)
    #expect(two.adit.now.justHung == [try two.adit.friend("Noor").id])
  }

  @Test func aLinkIsAnsweredOnce() async throws {
    let two = try await Pair(hung: false)
    guard case .link(let link) = await two.adit.desk.invite("Sam", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    let stranger = Phone(two.office, two.clock)
    await two.sam.tap(.acceptInvitation(link, named: "A", sea))
    await two.adit.look()
    await stranger.tap(.acceptInvitation(link, named: "A", sea))
    await two.adit.look()
    #expect(two.adit.now.friends.count == 1)
    // Nobody ever writes back, so that window comes down by itself, and it says so.
    #expect(stranger.now.friends.count == 1)
    two.clock.now = at(21, 12)
    #expect(stranger.now.friends.isEmpty && stranger.now.unanswered.map(\.name) == ["A"])
  }

  @Test func bothAnsweringEachOthersLinksIsOneFriend() async throws {
    let two = try await Pair(hung: false)
    await two.sam.tap(.setLook(sea))
    await two.sam.tap(.begin)
    guard case .link(let mine) = await two.adit.desk.invite("Sam", at: two.clock.now),
      case .link(let theirs) = await two.sam.desk.invite("Adit", at: two.clock.now)
    else {
      Issue.record("no link")
      return
    }
    await two.sam.tap(.acceptInvitation(mine, named: "Adit", sea))
    await two.adit.tap(.acceptInvitation(theirs, named: "Sam", rooftops))
    for _ in 0..<3 { await two.both() }
    #expect(two.adit.now.friends.count == 1 && two.sam.now.friends.count == 1)
    #expect(await two.adit.tap(.send(.talkTomorrow, to: try two.adit.friend().id)))
    await two.sam.look()
    #expect(two.sam.now.notes.values.first == .talkTomorrow)
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    await two.adit.look()
    #expect(two.adit.now.notes.values.first == .bigDay)
  }

  @Test func theirOwnLinkIsNoFriend() async throws {
    let two = try await Pair(hung: false)
    guard case .link(let link) = await two.adit.desk.invite("Sam", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    #expect(await !two.adit.tap(.acceptInvitation(link, named: "Me", sea)))
    #expect(two.adit.now.friends.isEmpty && two.adit.now.settings.look == rooftops)
  }

  @Test func twentyIsFullWithLinksCounted() async throws {
    let two = try await Pair(hung: false)
    for n in 0..<20 {
      guard case .link = await two.adit.desk.invite("\(n)", at: two.clock.now) else {
        Issue.record("no link \(n)")
        return
      }
    }
    #expect(two.adit.now.isFull)
    #expect(await two.adit.desk.invite("One more", at: two.clock.now) == .full)
    let first = try #require(two.adit.now.invited.first)
    await two.adit.tap(.endInvitation(first.id))
    #expect(!two.adit.now.isFull && two.adit.now.invited.count == 19)
    two.clock.now = at(18, 12)
    #expect(two.adit.now.invited.allSatisfy(\.hasEnded) && !two.adit.now.isFull)
  }

  /// The phone dies after any write and any call. When the app opens again it all still comes right.
  @Test(arguments: 0..<30)
  func stoppedAnywhereTheyStillMeet(calls: Int) async throws {
    for dies in [true, false] {
      let two = try await Pair(hung: false)
      guard case .link(let link) = await two.adit.desk.invite("Sam", at: two.clock.now) else {
        Issue.record("no link")
        return
      }
      for phone in [two.sam, two.adit] {
        if dies {
          phone.letters.state.withLock { $0.callsLeft = calls }
        } else {
          phone.store.state.withLock { $0.writesLeft = calls }
        }
      }
      await two.sam.tap(.acceptInvitation(link, named: "Adit", sea))
      await two.both()
      for phone in [two.sam, two.adit] {
        phone.letters.state.withLock { $0.callsLeft = nil }
        phone.store.state.withLock { $0.writesLeft = nil }
        phone.restart()
      }
      if two.sam.now.friends.isEmpty {
        await two.sam.tap(.acceptInvitation(link, named: "Adit", sea))
      }
      // The page that's still looking asks again when it opens.
      if two.sam.now.place == .looking { await two.sam.tap(.begin) }
      for _ in 0..<3 { await two.both() }
      #expect(two.adit.now.friends.map(\.name) == ["Sam"], "\(calls) \(dies)")
      #expect(await two.adit.tap(.send(.bigDay, to: try two.adit.friend().id)))
      #expect(await two.sam.tap(.send(.sleepIn, to: try two.sam.friend().id)))
      await two.both()
      #expect(two.sam.now.notes.values.first == .bigDay, "\(calls) \(dies)")
      #expect(two.adit.now.notes.values.first == .sleepIn, "\(calls) \(dies)")
    }
  }

  /// Hung in the night, it goes after the next noon: any earlier would say when they got up.
  @Test func aWindowHungAtNightGoesAfterNoon() async throws {
    let two = try await Pair(hung: false)
    guard case .link(let link) = await two.adit.desk.invite("Sam", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    await two.sam.tap(.setLook(sea))
    await two.sam.tap(.begin)
    two.clock.now = at(11, 1)
    #expect(await two.sam.tap(.acceptInvitation(link, named: "Adit", sea)))
    #expect(two.sam.now.friends.count == 1)
    for hour in [1, 5, 6, 9, 11] {
      two.clock.now = at(11, hour, 30)
      await two.both()
      #expect(two.sam.letters.sent.isEmpty && two.adit.now.friends.isEmpty)
    }
    two.clock.now = at(11, 12)
    await two.sam.look()
    await two.adit.look()
    #expect(two.adit.now.friends.count == 1)
  }

  @Test func aPageIsToldWhatBecameOfALink() async throws {
    let two = try await Pair(hung: false)
    #expect(await two.adit.tap(.invite("  Sam   the  second ")))
    guard case .link(let link) = two.adit.now.newLink else {
      Issue.record("no link")
      return
    }
    let invited = try #require(two.adit.now.invited.first)
    #expect(invited.link == link && invited.name == "Sam the second")
    await two.adit.tap(.doneWithLink)
    #expect(two.adit.now.newLink == nil && two.adit.now.invited.count == 1)

    await two.adit.tap(.openLink(link))
    #expect(two.adit.now.joining == .ownLink)
    await two.sam.tap(.openLink(link))
    #expect(
      two.sam.now.joining
        == .window(link, FriendWindow(look: rooftops, hour: .day, lightIsOn: true)))
    #expect(two.sam.now.place == .off)
    await two.sam.tap(.acceptInvitation(link, named: "Adit", sea))
    #expect(two.sam.now.joining == nil)
    await two.sam.tap(.openLink(link))
    #expect(two.sam.now.joining == .alreadyFriends(try two.sam.friend().id))
    if let other = URL(string: "https://example.com/w") { await two.sam.tap(.openLink(other)) }
    #expect(two.sam.now.joining == .notALink)
    await two.adit.tap(.endInvitation(invited.id))
    #expect(two.adit.now.invited.isEmpty)
  }
}
