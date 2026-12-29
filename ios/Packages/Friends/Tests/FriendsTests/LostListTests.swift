import Foundation
import Promises
import Testing

@testable import Friends

/// The list broke, and iCloud brings everyone back without their names. Someone who was taken down may
/// be among them, so nobody is there until this person has said so for each.
@Suite struct LostListTests {
  /// Ada with Sam and Noor, after her list broke and she began again.
  private func lost() async throws -> (Pair, noor: Phone) {
    let two = try await Pair()
    let noor = Phone(two.office, two.clock)
    try await Pair.hang(two.ada, noor, "Noor", "Adaline")
    await two.both()
    two.ada.store.state.withLock { $0.broken = true }
    two.ada.restart()
    #expect(await two.ada.tap(.begin))
    return (two, noor)
  }

  private func id(of phone: Phone) throws -> UUID {
    Person.id(of: try #require(phone.circle.box).publicKey)
  }

  @Test func nobodyIsThereUntilEachWasLookedAt() async throws {
    let (two, noor) = try await lost()
    let (sam, noors) = (try id(of: two.sam), try id(of: noor))
    var now = two.ada.now
    #expect(now.friends.isEmpty && Set(now.toCheck.map(\.id)) == [sam, noors])
    #expect(Set(now.windows.keys) == [sam, noors] && now.toCheck.allSatisfy(\.name.isEmpty))
    #expect(await two.ada.tap(.keep(sam, named: " Sam  wise ")))
    now = two.ada.now
    #expect(now.friends.isEmpty && now.toCheck.map(\.id) == [noors])
    #expect(await two.ada.tap(.keep(noors, named: "")))
    now = two.ada.now
    #expect(now.toCheck.isEmpty && Set(now.friends.map(\.id)) == [sam, noors])
    #expect(try two.ada.friend("Sam wise").id == sam)
  }

  @Test func nothingIsSentWhileSomeoneWaits() async throws {
    let (two, noor) = try await lost()
    let (sam, noors) = (try id(of: two.sam), try id(of: noor))
    let sent = two.ada.letters.sent.count
    await two.ada.tap(.setLook(sea))
    await two.ada.tap(.keep(sam, named: "Sam"))
    for id in [sam, noors] {
      #expect(await !two.ada.tap(.send(.bigDay, to: id)))
      #expect(await !two.ada.tap(.lend(.openSea, to: id)))
      #expect(await !two.ada.tap(.give(.openSea, receipt: Data([1]), to: id)))
      #expect(await !two.ada.tap(.askToTurnIn(at: at(10, 22), with: id)))
    }
    #expect(await two.ada.desk.invite("Kim", at: two.clock.now) == .notHere)
    await two.ada.look()
    two.ada.restart()
    await two.ada.look()
    #expect(two.ada.letters.sent.count == sent)
    #expect(await two.ada.tap(.keep(noors, named: "Noor")))
    #expect(await two.ada.tap(.send(.bigDay, to: sam)))
    #expect(two.ada.letters.sent.count > sent)
  }

  /// Their notes light nothing up. A new window of theirs isn't lost.
  @Test func nobodyIsHeardBeforeAYes() async throws {
    let (two, noor) = try await lost()
    let noors = try id(of: noor)
    let ada = try noor.friend().id
    for note in [Note.bigDay, .goodnight, .goToBed] { await noor.tap(.send(note, to: ada)) }
    await noor.tap(.askToTurnIn(at: at(10, 22), with: ada))
    await noor.tap(.lend(.openSea, to: ada))
    await noor.tap(.setLook(rooftops))
    await two.ada.look()
    #expect(two.ada.desk.note(at: two.clock.now) == nil)
    let now = two.ada.now
    #expect(now.notes.isEmpty && now.goToBed.isEmpty && now.turnIns == TurnIns().all)
    #expect(now.lent == nil && now.said.isEmpty)
    for person in now.toCheck { await two.ada.tap(.keep(person.id, named: "N")) }
    #expect(two.ada.now.notes.isEmpty && two.ada.now.goToBed.isEmpty)
    two.clock.now = at(11, 13)
    await two.ada.look()
    two.clock.now = at(12, 13)
    #expect(two.ada.now.windows[noors]?.look == rooftops)
  }

  @Test func whoeverIsRemovedStaysAway() async throws {
    let (two, noor) = try await lost()
    let (sam, noors) = (try id(of: two.sam), try id(of: noor))
    #expect(await two.ada.tap(.takeDown(noors)))
    #expect(await two.ada.tap(.keep(sam, named: "Sam")))
    let ada = try noor.friend().id
    await noor.tap(.send(.bigDay, to: ada))
    for _ in 0..<3 {
      await two.ada.look()
      two.ada.restart()
    }
    #expect(two.ada.now.friends.map(\.id) == [sam] && two.ada.now.toCheck.isEmpty)
    #expect(two.ada.now.notes.isEmpty)
  }

  /// They were taken down, and the list that said so is gone. A link they still hold brings them in
  /// only with a yes.
  @Test(arguments: [true, false]) func whoeverWasRemovedBeforeIsAskedAbout(_ yes: Bool) async throws
  {
    let two = try await Pair()
    await two.ada.tap(.takeDown(try two.ada.friend().id))
    await two.sam.look()
    two.ada.store.state.withLock { $0.broken = true }
    two.ada.restart()
    #expect(await two.ada.tap(.begin))
    #expect(two.ada.now.friends.isEmpty && two.ada.now.toCheck.isEmpty)
    await two.ada.tap(.setLook(rooftops))
    two.clock.now = at(12, 12)
    await two.both()
    try await askedAbout(two, yes)
  }

  /// A new iPhone never had the list of who was taken down.
  @Test func onANewIPhoneTheyAreAskedAboutToo() async throws {
    let two = try await Pair()
    await two.ada.tap(.takeDown(try two.ada.friend().id))
    await two.sam.look()
    two.ada.moveToNewIPhone()
    #expect(await two.ada.tap(.begin))
    #expect(two.ada.now.listWasLost)
    await two.ada.tap(.setLook(rooftops))
    two.clock.now = at(12, 12)
    await two.both()
    try await askedAbout(two, false)
  }

  private func askedAbout(_ two: Pair, _ yes: Bool) async throws {
    guard case .link(let link) = await two.ada.desk.invite("Someone", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    #expect(await two.sam.tap(.acceptInvitation(link, named: "Ada", sea)))
    two.clock.now += 16 * 60
    await two.ada.look()
    #expect(two.ada.now.friends.isEmpty && two.ada.now.windows.isEmpty)
    let back = try #require(two.ada.now.wantsBack.first)
    #expect(back.name == "Someone")
    #expect(await two.ada.tap(.letBack(back.id, yes)))
    #expect(two.ada.now.friends.count == (yes ? 1 : 0))
  }

  @Test func someoneNewIsNeverAsked() async throws {
    let two = try await Pair()
    #expect(!two.ada.now.listWasLost && !two.sam.now.listWasLost)
    #expect(two.ada.now.wantsBack.isEmpty && two.ada.now.toCheck.isEmpty)
  }

  /// Sharing less is a choice that a new iPhone doesn't undo.
  @Test func whatWasNotSharedStaysUnshared() async throws {
    let two = try await Pair()
    await two.ada.tap(.shareTimeZone(false))
    await two.ada.tap(.sayGoodnight(.byItself))
    await two.ada.tap(.goOutAt(TimeOfDay(22, 30)))
    await two.ada.look()
    two.ada.moveToNewIPhone()
    #expect(await two.ada.tap(.begin))
    let settings = two.ada.now.settings
    #expect(settings.look == rooftops && !settings.sharesTimeZone)
    #expect(settings.goodnight == .byItself && settings.goesOutAt == TimeOfDay(22, 30))
  }
}
