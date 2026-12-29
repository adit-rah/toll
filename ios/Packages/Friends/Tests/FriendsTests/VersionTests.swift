import Foundation
import Promises
import Testing

@testable import Friends

/// Friends, and one person's iPhones, don't all have the same version of the app.
@Suite struct VersionTests {
  private typealias Fields = [String: Any]

  private func fields(_ data: Data) throws -> Fields {
    try #require(try JSONSerialization.jsonObject(with: data) as? Fields)
  }

  /// Changes what's in someone's file, and opens the app again.
  private func edit(_ phone: Phone, _ change: (inout Fields) throws -> Void) throws {
    var kept = try fields(try #require(phone.store.state.withLock { $0.data }))
    try change(&kept)
    let data = try JSONSerialization.data(withJSONObject: kept)
    phone.store.state.withLock { $0.data = data }
    phone.restart()
  }

  private func three() async throws -> (Pair, noor: Phone) {
    let two = try await Pair()
    let noor = Phone(two.office, two.clock)
    try await Pair.hang(two.ada, noor, "Noor", "Adaline")
    await two.both()
    return (two, noor)
  }

  @Test func aFileFromBeforeAFieldIsRead() async throws {
    let (two, _) = try await three()
    let before = two.ada.circle
    try edit(two.ada) { kept in
      for name in ["hasLostLeft", "checksAll", "given", "unread"] { kept[name] = nil }
      kept["people"] = (kept["people"] as? [Fields])?.map { person in
        person.filter { $0.key != "mustCheck" }
      }
    }
    #expect(two.ada.now.place == .here && two.ada.circle == before)
  }

  @Test func aGiftFromBeforeItCouldBePutAwayIsRead() throws {
    let gift = Circle.Gift(
      id: "gift", friend: UUID(), window: .openSea, receipt: Data([1]), night: night(10))
    var kept = try fields(try JSONEncoder().encode(gift))
    kept["isPutAway"] = nil
    let data = try JSONSerialization.data(withJSONObject: kept)
    #expect(try JSONDecoder().decode(Circle.Gift.self, from: data) == gift)
  }

  @Test func oneBadEntryCostsOneEntry() async throws {
    let (two, _) = try await three()
    let ada = two.ada
    #expect(await ada.desk.invite("Kim", at: two.clock.now) != .notHere)
    let before = ada.circle
    let lists = [
      "people", "asked", "answered", "returning", "presents", "given", "left", "toRefuse", "toEnd",
      "toDrop", "letters", "opened",
    ]
    for list in lists {
      try edit(ada) { kept in
        kept[list] = [["from": "later", "n": [1, 2.5, true]]] + (kept[list] as? [Any] ?? [])
      }
      #expect(ada.now.place == .here, "\(list)")
    }
    var after = ada.circle
    #expect(after.unread?.count == lists.count)
    #expect(after.hasLostLeft && after.checksAll)
    // What couldn't be read is still there after the next change.
    #expect(await ada.tap(.pin(try ada.friend("Noor").id, true)))
    ada.restart()
    #expect(ada.circle.unread == after.unread)
    #expect(ada.now.friends.count == 2 && ada.now.toCheck.isEmpty)
    after.unread = nil
    after.hasLostLeft = false
    after.checksAll = false
    #expect(after == before)
  }

  /// They come back without their name. Nobody else waits for that.
  @Test func aFriendWhoCantBeReadComesBack() async throws {
    let (two, _) = try await three()
    let sam = try two.ada.friend("Samwise").id
    try edit(two.ada) { kept in
      kept["people"] = (kept["people"] as? [Fields])?.map { person in
        person["name"] as? String == "Samwise" ? person.merging(["isQuiet": "?"]) { $1 } : person
      }
    }
    #expect(two.ada.now.friends.map(\.name) == ["Noor"])
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    await two.ada.look()
    #expect(Set(two.ada.now.friends.map(\.name)) == ["", "Noor"])
    #expect(two.ada.now.toCheck.isEmpty && two.ada.now.notes[sam] == .bigDay)
    // Read again, the entry gives only the name.
    try edit(two.ada) { kept in
      let entries = (kept["unread"] as? Fields)?["people"] as? [Fields]
      kept["unread"] = ["people": entries?.map { $0.merging(["isQuiet": true]) { $1 } }]
    }
    #expect(two.ada.now.friends.count == 2)
    #expect(try !two.ada.friend("Samwise").isQuiet)
  }

  /// iCloud hasn't got them either. A version that can read the entry has them back, with their name and
  /// what they wrote meanwhile.
  @Test func aLaterVersionTriesAgain() async throws {
    let (two, _) = try await three()
    let sam = try #require(two.ada.circle.people.first { $0.name == "Samwise" })
    try await two.ada.letters.real.remember(Data("odd".utf8), for: sam.myPass)
    func edit(_ quiet: Any, in people: Any?) -> [Fields]? {
      (people as? [Fields])?.map { person in
        person["name"] as? String == "Samwise" ? person.merging(["isQuiet": quiet]) { $1 } : person
      }
    }
    try self.edit(two.ada) { $0["people"] = edit("?", in: $0["people"]) }
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    for _ in 0..<2 { await two.ada.look() }
    #expect(await two.ada.tap(.pin(try two.ada.friend("Noor").id, true)))
    #expect(two.ada.now.friends.map(\.name) == ["Noor"] && two.ada.now.notes.isEmpty)
    try self.edit(two.ada) { kept in
      var unread = kept["unread"] as? Fields
      let people = edit(false, in: unread?["people"])
      unread?["people"] = people
      kept["unread"] = unread
    }
    #expect(two.ada.circle.unread == nil)
    await two.ada.look()
    #expect(two.ada.now.notes[try two.ada.friend("Samwise").id] == .bigDay)
    #expect(two.ada.now.friends.count == 2)
  }

  /// The entry may have been of someone who was taken down, so nobody comes in unasked.
  @Test func whoWasTakenDownStaysAwayWhenThatCantBeRead() async throws {
    let two = try await Pair()
    await two.ada.tap(.takeDown(try two.ada.friend().id))
    await two.both()
    two.clock.now = at(12, 12)
    await two.both()
    let before = two.ada.circle
    #expect(!before.left.isEmpty)
    two.ada.restart()
    #expect(two.ada.circle == before)
    try edit(two.ada) { $0["left"] = [7] }
    guard case .link(let link) = await two.ada.desk.invite("Kim", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    #expect(await two.sam.tap(.acceptInvitation(link, named: "Ada", sea)))
    two.clock.now += 16 * 60
    await two.ada.look()
    #expect(two.ada.now.friends.isEmpty && two.ada.now.wantsBack.count == 1)
  }

  @Test func choicesThatCantBeReadShareNothing() async throws {
    let two = try await Pair()
    let sent = two.ada.letters.sent.count
    try edit(two.ada) { $0["settings"] = ["sharesTimeZone": "maybe"] }
    #expect(two.ada.now.friends.count == 1 && !two.ada.now.settings.sharesTimeZone)
    #expect(!two.ada.now.settings.mayTellMe && two.ada.now.settings.look == nil)
    await two.ada.look()
    #expect(two.ada.letters.sent.count == sent)
  }

  /// Another of their iPhones has a newer version, and wrote more about a friend than this one knows.
  @Test func whatANewerVersionRememberedIsWrittenBack() async throws {
    let two = try await Pair()
    let person = try #require(two.ada.circle.people.first)
    var about = try fields(try #require(person.remembered))
    var seen = try #require(about["seen"] as? Fields)
    var look = try #require(seen["look"] as? Fields)
    look["frame"] = "gold"
    look["shape"] = "star"
    look["curtain"] = "red"
    seen["look"] = look
    about["seen"] = seen
    about["later"] = ["a": [1, 2]]
    try await two.ada.letters.real.remember(
      try JSONSerialization.data(withJSONObject: about), for: person.myPass)

    two.ada.moveToNewIPhone()
    #expect(await two.ada.tap(.begin))
    #expect(
      two.ada.now.windows[person.id]?.look
        == WindowLook(
          window: sea.window, shape: .panes, frame: .white))
    await two.ada.tap(.setLook(rooftops))
    await two.ada.tap(.pin(person.id, true))
    await two.ada.look()

    let all = try await two.ada.letters.remembered()
    let kept = try fields(try #require(all.first))
    let keptLook = (kept["seen"] as? Fields)?["look"] as? Fields
    #expect(all.count == 1 && kept["isPinned"] as? Bool == true)
    #expect(keptLook?["frame"] as? String == "gold" && keptLook?["curtain"] as? String == "red")
    #expect((kept["later"] as? [String: [Int]]) == ["a": [1, 2]])
  }

  /// Which kinds of note a friend's version understands, by the newest thing they wrote.
  @Test func whatAFriendsVersionReadsIsKnown() async throws {
    let two = try await Pair()
    var circle = two.ada.circle
    let sam = try #require(circle.people.first).box.publicKey
    func hear(_ content: NoteContent, _ order: UInt64, _ reads: Int?) {
      circle.take(
        Received(id: "\(order)", sender: sam, content: content, order: order, reads: reads),
        at: at(10, 13), in: calendar(), pass: { WritePass(secret: "one") })
    }
    #expect(circle.people.first?.reads == nil)
    hear(.window(sea), 1_000_002, 3)
    #expect(circle.people.first?.reads == 3)
    hear(.said(.bigDay, night: night(10)), 1_000_001, 2)
    #expect(circle.people.first?.reads == 3)
    let kept = try JSONDecoder().decode(Circle.self, from: try JSONEncoder().encode(circle))
    #expect(kept == circle)
    let person = try #require(kept.people.first)
    #expect(Remembered(person).person.reads == 3)
  }

  @Test func whatIsNoLongerThereIsNotWrittenBack() throws {
    let old = Unread.fields(["a": .whole(1), "b": .whole(2), "new": .text("x")])
    let known = Unread.fields(["a": .whole(1), "b": .whole(2)])
    #expect(
      Unread.write(.fields(["a": .whole(3)]), over: old, known: known)
        == .fields(["a": .whole(3), "new": .text("x")]))
    #expect(Unread.write(known, over: old, known: known) == old)
  }
}
