import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

struct PlaceTests {
  @Test func nothingIsAskedBeforeFriendsIsChosen() async throws {
    let two = try await Pair(hung: false)
    await two.sam.look()
    await two.sam.tap(.setLook(sea))
    await two.sam.tap(.sayGoodnight(.byItself))
    #expect(two.sam.now.place == .off && two.sam.letters.state.withLock { $0.others } == 0)
    #expect(await two.sam.desk.invite("Adit", at: two.clock.now) == .notHere)
  }

  /// Held by another of their iPhones: no windows, nothing sent, and nothing moves without a yes.
  @Test func friendsOnAnotherIPhoneWaitForAYes() async throws {
    let two = try await Pair()
    two.adit.letters.state.withLock { $0.place = .elsewhere }
    await two.adit.look()
    #expect(two.adit.now.place == .elsewhere && two.adit.now.friends.isEmpty)
    let sent = two.adit.letters.sent.count
    #expect(await !two.adit.tap(.begin))
    await two.adit.tap(.setLook(sea))
    await two.adit.look()
    #expect(two.adit.now.place == .elsewhere && two.adit.letters.sent.count == sent)
    #expect(await two.adit.tap(.useHere))
    #expect(two.adit.now.place == .here && two.adit.now.friends.count == 1)
    #expect(two.adit.letters.sent.count == sent + 1)
  }

  /// Said yes with no internet: it's done when the app is opened again.
  @Test func aYesWithNoInternetIsKept() async throws {
    let two = try await Pair(hung: false)
    await two.office.goDown()
    #expect(await !two.sam.tap(.begin))
    #expect(two.sam.now.place == .looking)
    await two.office.goDown(false)
    two.sam.restart()
    await two.sam.look()
    #expect(two.sam.now.place == .here)
  }

  @Test func windowsStayWhileICloudIsAway() async throws {
    let two = try await Pair()
    two.adit.letters.state.withLock { $0.place = .notFound }
    await two.adit.look()
    #expect(two.adit.now.place == .looking && two.adit.now.friends.count == 1)
    two.adit.letters.state.withLock { $0.place = nil }
    await two.adit.look()
    #expect(two.adit.now.place == .here && two.adit.now.friends.count == 1)
  }

  /// The post office forgets whoever isn't on the list, so nothing is read with a list that can't be.
  @Test func aListThatCantBeOpenedIsLeftAlone() async throws {
    let two = try await Pair()
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    let kept = two.adit.store.state.withLock { $0.data }
    two.adit.store.state.withLock { $0.shut = true }
    two.adit.restart()
    let calls = two.adit.letters.state.withLock { $0.others }
    #expect(two.adit.now.place == .unread)
    await two.adit.look()
    #expect(await !two.adit.tap(.setLook(sea)))
    #expect(two.adit.letters.state.withLock { $0.others } == calls)
    #expect(two.adit.store.state.withLock { $0.data } == kept)
    two.adit.store.state.withLock { $0.shut = false }
    await two.adit.look()
    #expect(two.adit.now.place == .here && two.adit.now.notes.values.first == .bigDay)
  }

  @Test func aBrokenListIsBegunAgainOnlyWhenAsked() async throws {
    let two = try await Pair()
    two.adit.store.state.withLock { $0.broken = true }
    two.adit.restart()
    await two.adit.look()
    #expect(two.adit.now.place == .unread)
    #expect(two.adit.store.state.withLock { $0.broken })
    #expect(await two.adit.tap(.begin))
    #expect(two.adit.now.place == .here)
  }

  @Test func withNoRoomNothingIsSaidOrSent() async throws {
    let two = try await Pair()
    let sent = two.adit.letters.sent.count
    two.adit.store.state.withLock { $0.isFull = true }
    #expect(await !two.adit.tap(.send(.goodnight, to: try two.adit.friend().id)))
    #expect(await !two.adit.tap(.setLook(sea)))
    #expect(await two.adit.desk.invite("Noor", at: two.clock.now) == .notSaved)
    #expect(two.adit.letters.sent.count == sent && two.adit.now.wasNotSaved)
    // What comes meanwhile waits, and nothing is lost.
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    await two.adit.look()
    two.adit.store.state.withLock { $0.isFull = false }
    await two.adit.look()
    #expect(two.adit.now.notes.values.first == .bigDay)
  }

  @Test func turningOffWithNoInternetIsToldLater() async throws {
    let two = try await Pair()
    await two.office.goDown()
    #expect(await two.adit.tap(.turnOff))
    #expect(two.adit.now.place == .off)
    await two.office.goDown(false)
    two.adit.restart()
    await two.adit.look()
    #expect(!two.adit.circle.mustClose && two.adit.now.place == .off)
  }

  /// On a new iPhone the windows are back, without what they were called. Whoever was removed or left
  /// quiet isn't.
  @Test func friendsComeAlongToANewIPhone() async throws {
    let two = try await Pair()
    for name in ["Noor", "Kim", "Lee"] {
      try await Pair.hang(two.adit, Phone(two.office, two.clock), name, "A")
    }
    let sam = try two.adit.friend("Samwise").id
    await two.adit.tap(.mayTell(sam, false))
    await two.adit.tap(.goQuiet(try two.adit.friend("Kim").id))
    await two.adit.tap(.takeDown(try two.adit.friend("Lee").id))
    await two.adit.look()
    two.adit.moveToNewIPhone()
    await two.adit.look()
    #expect(two.adit.now.place == .off && two.adit.now.friends.isEmpty)
    #expect(await two.adit.tap(.begin))
    let back = two.adit.now.friends
    #expect(back.count == 2 && back.allSatisfy { $0.name.isEmpty && !$0.isQuiet })
    #expect(back.first { $0.id == sam }?.mayTellMe == false)
    #expect(!two.adit.now.mayChooseWindow && two.adit.now.justHung.isEmpty)
    await two.adit.tap(.setLook(rooftops))
    #expect(await two.adit.tap(.send(.bigDay, to: sam)))
    #expect(await two.sam.tap(.send(.sleepIn, to: try two.sam.friend().id)))
    await two.both()
    #expect(two.sam.now.notes.values.first == .bigDay && two.adit.now.notes[sam] == .sleepIn)
  }

  /// No name anyone typed is in anything that leaves, or anywhere a lock time could be.
  @Test func noNameLeavesThePhone() async throws {
    let two = try await Pair()
    let id = try two.adit.friend().id
    guard case .link(let link) = await two.sam.desk.invite("Zebedee", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    for command in AwakeTests.everything(id, link: link, now: two.clock.now) {
      await two.adit.tap(command)
    }
    await two.adit.tap(.takeDown(id))
    await two.both()
    for phone in [two.adit, two.sam] {
      let (sent, links) = phone.letters.state.withLock { ($0.sent, $0.links) }
      let kept = phone.letters.state.withLock { $0.remembered }
      #expect(!kept.isEmpty)
      for about in kept {
        let text = String(decoding: about, as: UTF8.self)
        for name in ["Zebedee", "Samwise", "Aditya"] { #expect(!text.contains(name)) }
      }
      #expect(!sent.isEmpty)
      for letter in sent {
        let text = String(decoding: try JSONEncoder().encode(letter.content), as: UTF8.self)
        for name in ["Zebedee", "Samwise", "Aditya"] { #expect(!text.contains(name)) }
      }
      for link in links {
        let hidden = String(describing: phone.letters.invitation(from: link))
        for name in ["Zebedee", "Samwise", "Aditya"] {
          #expect(!hidden.contains(name) && !link.absoluteString.contains(name))
        }
      }
    }
  }

  @Test func theListReadsBackAsItWas() async throws {
    let two = try await Pair()
    await two.sam.tap(.send(.goodnight, to: try two.sam.friend().id))
    await two.adit.tap(.askToTurnIn(at: at(10, 22), with: try two.adit.friend().id))
    await two.adit.look()
    let before = two.adit.now
    two.adit.restart()
    #expect(two.adit.now == before)
  }
}
