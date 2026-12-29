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
    #expect(await two.sam.desk.invite("Ada", at: two.clock.now) == .notHere)
  }

  /// Held by another of their iPhones: no windows, nothing sent, and nothing moves without a yes.
  @Test func friendsOnAnotherIPhoneWaitForAYes() async throws {
    let two = try await Pair()
    two.ada.letters.state.withLock { $0.place = .elsewhere }
    await two.ada.look()
    #expect(two.ada.now.place == .elsewhere && two.ada.now.friends.isEmpty)
    let sent = two.ada.letters.sent.count
    #expect(await !two.ada.tap(.begin))
    await two.ada.tap(.setLook(sea))
    await two.ada.look()
    #expect(two.ada.now.place == .elsewhere && two.ada.letters.sent.count == sent)
    #expect(await two.ada.tap(.useHere))
    #expect(two.ada.now.place == .here && two.ada.now.friends.count == 1)
    // Moving is no note. The new window goes with the next one.
    #expect(two.ada.letters.sent.count == sent)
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
    two.ada.letters.state.withLock { $0.place = .notFound }
    await two.ada.look()
    #expect(two.ada.now.place == .looking && two.ada.now.friends.count == 1)
    two.ada.letters.state.withLock { $0.place = nil }
    await two.ada.look()
    #expect(two.ada.now.place == .here && two.ada.now.friends.count == 1)
  }

  /// The post office forgets whoever isn't on the list, so nothing is read with a list that can't be.
  @Test func aListThatCantBeOpenedIsLeftAlone() async throws {
    let two = try await Pair()
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    let kept = two.ada.store.state.withLock { $0.data }
    two.ada.store.state.withLock { $0.shut = true }
    two.ada.restart()
    let calls = two.ada.letters.state.withLock { $0.others }
    #expect(two.ada.now.place == .unread)
    await two.ada.look()
    #expect(await !two.ada.tap(.setLook(sea)))
    #expect(two.ada.letters.state.withLock { $0.others } == calls)
    #expect(two.ada.store.state.withLock { $0.data } == kept)
    two.ada.store.state.withLock { $0.shut = false }
    await two.ada.look()
    #expect(two.ada.now.place == .here && two.ada.now.notes.values.first == .bigDay)
  }

  @Test func aBrokenListIsBegunAgainOnlyWhenAsked() async throws {
    let two = try await Pair()
    two.ada.store.state.withLock { $0.broken = true }
    two.ada.restart()
    await two.ada.look()
    #expect(two.ada.now.place == .unread)
    #expect(two.ada.store.state.withLock { $0.broken })
    #expect(await two.ada.tap(.begin))
    #expect(two.ada.now.place == .here)
    #expect(two.ada.now.friends.isEmpty && two.ada.now.toCheck.count == 1)
  }

  @Test func withNoRoomNothingIsSaidOrSent() async throws {
    let two = try await Pair()
    let sent = two.ada.letters.sent.count
    two.ada.store.state.withLock { $0.isFull = true }
    #expect(await !two.ada.tap(.send(.goodnight, to: try two.ada.friend().id)))
    #expect(await !two.ada.tap(.setLook(sea)))
    #expect(await two.ada.desk.invite("Noor", at: two.clock.now) == .notSaved)
    #expect(two.ada.letters.sent.count == sent && two.ada.now.wasNotSaved)
    // What comes meanwhile waits, and nothing is lost.
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    await two.ada.look()
    two.ada.store.state.withLock { $0.isFull = false }
    await two.ada.look()
    #expect(two.ada.now.notes.values.first == .bigDay)
  }

  @Test func turningOffWithNoInternetIsToldLater() async throws {
    let two = try await Pair()
    await two.office.goDown()
    #expect(await two.ada.tap(.turnOff))
    #expect(two.ada.now.place == .off)
    await two.office.goDown(false)
    two.ada.restart()
    await two.ada.look()
    #expect(!two.ada.circle.mustClose && two.ada.now.place == .off)
  }

  /// On a new iPhone the windows are back, without what they were called, and whoever was left quiet
  /// is still quiet. Whoever was removed isn't back.
  @Test func friendsComeAlongToANewIPhone() async throws {
    let two = try await Pair()
    for name in ["Noor", "Kim", "Lee"] {
      try await Pair.hang(two.ada, Phone(two.office, two.clock), name, "A")
    }
    let sam = try two.ada.friend("Samwise").id
    await two.ada.tap(.mayTell(sam, false))
    await two.ada.tap(.goQuiet(try two.ada.friend("Kim").id))
    await two.ada.tap(.takeDown(try two.ada.friend("Lee").id))
    await two.ada.look()
    two.ada.moveToNewIPhone()
    await two.ada.look()
    #expect(two.ada.now.place == .off && two.ada.now.friends.isEmpty)
    #expect(await two.ada.tap(.begin))
    let back = two.ada.now.friends
    #expect(back.count == 3 && back.allSatisfy { $0.name.isEmpty })
    #expect(back.count { $0.isQuiet } == 1)
    #expect(back.first { $0.id == sam }?.mayTellMe == false)
    #expect(!two.ada.now.mayChooseWindow && two.ada.now.justHung.isEmpty)
    await two.ada.tap(.setLook(rooftops))
    #expect(await two.ada.tap(.send(.bigDay, to: sam)))
    #expect(await two.sam.tap(.send(.sleepIn, to: try two.sam.friend().id)))
    await two.both()
    #expect(two.sam.now.notes.values.first == .bigDay && two.ada.now.notes[sam] == .sleepIn)
  }

  /// No name anyone typed is in anything that leaves, or anywhere a lock time could be.
  @Test func noNameLeavesThePhone() async throws {
    let two = try await Pair()
    let id = try two.ada.friend().id
    guard case .link(let link) = await two.sam.desk.invite("Zebedee", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    for command in AwakeTests.everything(id, link: link, now: two.clock.now) {
      await two.ada.tap(command)
    }
    await two.ada.tap(.takeDown(id))
    await two.both()
    for phone in [two.ada, two.sam] {
      let (sent, links) = phone.letters.state.withLock { ($0.sent, $0.links) }
      let kept = phone.letters.state.withLock { $0.remembered }
      #expect(!kept.isEmpty)
      for about in kept {
        let text = String(decoding: about, as: UTF8.self)
        for name in ["Zebedee", "Samwise", "Adaline"] { #expect(!text.contains(name)) }
      }
      #expect(!sent.isEmpty)
      for letter in sent {
        let text = String(decoding: try JSONEncoder().encode(letter.content), as: UTF8.self)
        for name in ["Zebedee", "Samwise", "Adaline"] { #expect(!text.contains(name)) }
      }
      for link in links {
        let hidden = String(describing: phone.letters.invitation(from: link))
        for name in ["Zebedee", "Samwise", "Adaline"] {
          #expect(!hidden.contains(name) && !link.absoluteString.contains(name))
        }
      }
    }
  }

  @Test func theListReadsBackAsItWas() async throws {
    let two = try await Pair()
    await two.sam.tap(.send(.goodnight, to: try two.sam.friend().id))
    await two.ada.tap(.askToTurnIn(at: at(10, 22), with: try two.ada.friend().id))
    await two.ada.look()
    let before = two.ada.now
    two.ada.restart()
    #expect(two.ada.now == before)
  }
}
