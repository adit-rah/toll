import Foundation
import Promises
import Testing

@testable import Sealing

// Two friends don't update on the same day. "Later" is a version after this one, which writes things
// this one has never heard of.

private let day = 86_400.0
private let pane = WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue)

private struct Friends {
  let writer = PhoneKeys()
  let reader = PhoneKeys()
  var inbox = Inbox()

  var both: Set<Data> {
    get throws { [try writer.publicKey()] }
  }

  /// Seals whatever bytes a later version might, and takes it as this one does.
  mutating func arrives(_ json: String, order: UInt64 = 1, at now: Date = noon) throws -> Received?
  {
    let note = try Sealer(writer).piece(
      0, of: Data(json.utf8), id: randomBytes(16), order: order, to: reader.publicKey(), at: now)
    return inbox.take(
      try Sealer(reader).open(SealedNote(bytes: note, shows: false)), friends: try both,
      hash: "h\(order)", at: now)
  }

  mutating func update(at now: Date, friends: Set<Data>? = nil) throws {
    inbox.revisit(
      Sealer(reader), friends: try friends ?? both, at: now, invited: { _ in [] },
      reading: { data in
        String(decoding: data, as: UTF8.self).contains("wave")
          ? (NoteContent.takeDown, 2) : nil
      })
  }

  mutating func restart() throws {
    inbox = try JSONDecoder().decode(Inbox.self, from: JSONEncoder().encode(inbox))
  }
}

private let wave = #"{"note":{"wave":{"hand":"left"}},"reads":2}"#

@Test func aKindFromALaterVersionIsKeptAndReadAfterAnUpdate() throws {
  var friends = Friends()
  #expect(try friends.arrives(wave) == nil)
  #expect(friends.inbox.unread.isEmpty)
  // The server is told it's done with, exactly as for one that was read and finished.
  #expect(friends.inbox.toErase == ["h1"])
  try friends.restart()
  try friends.update(at: noon + 13 * day)
  #expect(friends.inbox.unread.map(\.content) == [.takeDown])
  #expect(friends.inbox.unread.map(\.reads) == [2])
  try friends.update(at: noon + 13 * day)
  #expect(friends.inbox.unread.count == 1)
}

@Test func aNewValueInAKnownKindIsKeptToo() throws {
  var friends = Friends()
  let said = #"{"note":{"said":{"_0":"wave","night":{"day":15,"month":1,"year":2027}}}}"#
  #expect(try friends.arrives(said) == nil)
  try friends.update(at: noon)
  #expect(friends.inbox.unread.count == 1)
}

@Test func whatIsKeptEndsWithItsTimeOrItsFriend() throws {
  var friends = Friends()
  _ = try friends.arrives(wave)
  var removed = friends
  try friends.update(at: noon + 15 * day)
  #expect(friends.inbox.unread.isEmpty)
  removed.inbox.drop(allBut: [], voided: [])
  try removed.update(at: noon)
  #expect(removed.inbox.unread.isEmpty)
}

@Test func oneFriendCanOnlyHaveSoMuchKept() throws {
  var friends = Friends()
  for n in 0..<(Numbers.mostKeptFromOne + 5) {
    _ = try friends.arrives(wave, order: UInt64(n + 1))
  }
  try friends.update(at: noon)
  #expect(friends.inbox.unread.count == Numbers.mostKeptFromOne)
  #expect(friends.inbox.unread.first?.order == 6)
  // Nonsense isn't kept at all.
  var noise = Friends()
  _ = try noise.arrives("{\"wave\":1}")
  try noise.update(at: noon)
  #expect(noise.inbox.unread.isEmpty)
}

@Test func aStrangersNotesGoBeforeAFriends() {
  var inbox = Inbox()
  func note(_ n: Int, known: Bool) -> Inbox.Kept {
    Inbox.Kept(
      name: "\(n)", sender: Data([UInt8(n)]), order: 1, data: Data(wave.utf8), sent: 0, until: 0,
      known: known)
  }
  inbox.keep(note(0, known: true))
  for n in 1...(Numbers.mostKept + 3) { inbox.keep(note(n, known: false)) }
  #expect(inbox.kept.count == Numbers.mostKept)
  #expect(inbox.kept.first?.known == true)
}

@Test func anOlderAndANewerPhoneReadEachOther() throws {
  var friends = Friends()
  // From one that says nothing of what it understands.
  let older = try #require(try friends.arrives(#"{"note":{"takeDown":{}}}"#))
  #expect(older.reads == nil)
  // From a later one that added a value to the envelope and to a note.
  let newer = try #require(
    try friends.arrives(
      #"{"new":true,"note":{"takeDown":{"why":"moved"}},"reads":7}"#, order: 2))
  #expect(newer.content == .takeDown && newer.reads == 7)
  // And this one says what it understands on every note.
  let sent = try Sealer.encode(.window(pane))
  #expect(Envelope(sent)?.reads == NoteContent.reads)
}

@Test func aWindowDrawnALaterWayIsStillAWindow() throws {
  var friends = Friends()
  let sent = String(decoding: try Sealer.encode(.window(pane)), as: UTF8.self)
    .replacingOccurrences(of: "arch", with: "gable")
  let got = try #require(try friends.arrives(sent))
  #expect(got.content == .window(WindowLook(window: pane.window, shape: .panes, frame: .blue)))
}

@Test func aSealFromALaterVersionWaitsForIt() throws {
  var friends = Friends()
  let good = try Sealer(friends.writer).seal(
    .takeDown, to: friends.reader.publicKey(), at: noon)[0]
  var later = good.bytes
  later[later.startIndex] = 2
  #expect(Sealer.isLater(later) && !Sealer.isLater(good.bytes))
  #expect(throws: SealingError.cannotOpen) {
    try Sealer(friends.reader).open(SealedNote(bytes: later, shows: false))
  }
  friends.inbox.keep(shut: later, at: noon)
  try friends.update(at: noon + day)
  #expect(friends.inbox.shut.map(\.bytes) == [later])
  try friends.update(at: noon + 15 * day)
  #expect(friends.inbox.shut.isEmpty)
  // Once it can be opened, its age is counted from when it came, not from now.
  friends.inbox.keep(shut: good.bytes, at: noon)
  try friends.restart()
  try friends.update(at: noon + 10 * day)
  #expect(friends.inbox.unread.map(\.content) == [.takeDown])
}

@Test func anAnsweredLinkIsStillAnsweredAfterARestart() throws {
  var inbox = Inbox()
  let reader = PhoneKeys()
  let link = randomBytes(16).urlSafe
  func answer(from writer: PhoneKeys) throws -> Opened {
    let hello = NoteContent.hello(
      .init(
        box: BoxAddress(number: randomBytes(16).urlSafe, publicKey: try writer.publicKey()),
        pass: WritePass(secret: randomBytes(32).urlSafe), look: pane, timeZone: nil,
        answering: link))
    let note = try Sealer(writer).seal(hello, to: reader.publicKey(), at: noon)[0]
    return try Sealer(reader).open(note)
  }
  let first = try answer(from: PhoneKeys())
  #expect(inbox.take(first, friends: [], invited: [link], at: noon) != nil)
  inbox = try JSONDecoder().decode(Inbox.self, from: JSONEncoder().encode(inbox))
  #expect(inbox.unread.count == 1)
  let second = try answer(from: PhoneKeys())
  #expect(inbox.take(second, friends: [], invited: [link], at: noon) == nil)
}

@Test func oneEntryThatCannotBeReadCostsOneEntry() throws {
  var friends = Friends()
  for n in 1...3 {
    _ = try friends.arrives(#"{"note":{"takeDown":{}}}"#, order: UInt64(n))
  }
  let saved = try JSONEncoder().encode(friends.inbox)
  var object = try #require(try JSONSerialization.jsonObject(with: saved) as? [String: Any])
  var held = try #require(object["held"] as? [Any])
  held[1] = ["from": "later"]
  object["held"] = held
  object["pieces"] = 5
  let inbox = try JSONDecoder().decode(
    Inbox.self, from: JSONSerialization.data(withJSONObject: object))
  #expect(inbox.unread.map(\.order) == [1, 3])
}
