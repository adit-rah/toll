import Foundation
import Promises
import Testing

@testable import Sealing

let noon = Date(timeIntervalSince1970: 1_800_000_000)
let night = Night(year: 2027, month: 1, day: 15)
let look = WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue)

// As the app makes them: anything of another shape is refused.
private let number = randomBytes(16).urlSafe
private let secret = randomBytes(16).urlSafe
private let anyPass = WritePass(secret: randomBytes(32).urlSafe)

private func hello(from keys: PhoneKeys) throws -> NoteContent {
  .hello(
    .init(
      box: BoxAddress(number: number, publicKey: try keys.publicKey()),
      pass: anyPass, look: look, timeZone: "America/Toronto",
      answering: secret))
}

let everyKind: [NoteContent] =
  Note.allCases.map { .said($0, night: night) } + [
    .turnInAsk(at: noon + 3600, night: night),
    .turnInAnswer(yes: true, at: noon + 3600, night: night),
    .turnInAnswer(yes: false, at: noon + 3600, night: night),
    .lend(look.window, night: night),
    .gift(look.window, receipt: Data((0..<6000).map { UInt8($0 % 251) }), again: false),
    .window(look),
    .timeZone("Europe/Paris"),
    .timeZone(nil),
    .goesOutAt(TimeOfDay(23, 10)),
    .goesOutAt(nil),
    .gotGift(Data(repeating: 9, count: 32)), .takeDown,
  ]

private struct Pair {
  let adit = PhoneKeys()
  let sam = PhoneKeys()

  func send(_ content: NoteContent, at now: Date = noon) throws -> [SealedNote] {
    try Sealer(adit).seal(content, to: sam.publicKey(), at: now)
  }

  func receive(_ notes: [SealedNote], at now: Date = noon, inbox: inout Inbox) throws -> [Received]
  {
    let friends: Set<Data> = [try adit.publicKey()]
    return try notes.compactMap { inbox.take(try Sealer(sam).open($0), friends: friends, at: now) }
  }
}

@Test(arguments: everyKind) func everyKindArrivesAsItWasSent(content: NoteContent) throws {
  let pair = Pair()
  var inbox = Inbox()
  let notes = try pair.send(content)
  #expect(notes.allSatisfy { $0.bytes.count == SealedNote.length })
  let got = try pair.receive(notes, inbox: &inbox)
  #expect(got.map(\.content) == [content])
  #expect(got.map(\.sender) == [try pair.adit.publicKey()])
}

@Test func aHelloIsHeardFromSomeoneNewAndOnlyWithTheirOwnKey() throws {
  let pair = Pair()
  var inbox = Inbox()
  let honest = try Sealer(pair.sam).open(pair.send(try hello(from: pair.adit))[0])
  // Only as the answer to a link that's out, and only from the first to answer it.
  #expect(inbox.take(honest, friends: [], at: noon) == nil)
  inbox = Inbox()
  #expect(inbox.take(honest, friends: [], invited: [secret], at: noon) != nil)
  let other = PhoneKeys()
  let second = try Sealer(pair.sam).open(
    Sealer(other).seal(try hello(from: other), to: pair.sam.publicKey(), at: noon)[0])
  #expect(inbox.take(second, friends: [], invited: [secret], at: noon) == nil)
  let borrowed = try Sealer(pair.sam).open(pair.send(try hello(from: PhoneKeys()))[0])
  #expect(inbox.take(borrowed, friends: [], invited: [secret], at: noon) == nil)
}

@Test func someoneWhoIsNotAFriendIsNotHeard() throws {
  let pair = Pair()
  var inbox = Inbox()
  let opened = try Sealer(pair.sam).open(pair.send(.said(.goToBed, night: night))[0])
  #expect(inbox.take(opened, friends: [try PhoneKeys().publicKey()], at: noon) == nil)
}

@Test func onlyTheFriendItIsForCanOpenIt() throws {
  let pair = Pair()
  let note = try pair.send(.said(.goodnight, night: night))[0]
  #expect(throws: SealingError.cannotOpen) { try Sealer(PhoneKeys()).open(note) }
  // Not even the phone that sealed it.
  #expect(throws: SealingError.cannotOpen) { try Sealer(pair.adit).open(note) }
}

@Test(arguments: [0, 1, 32, 33, 500, 1007, 1008, 1023])
func anyChangeOnTheWayIsRefused(at index: Int) throws {
  let pair = Pair()
  var bytes = try pair.send(.said(.goodnight, night: night))[0].bytes
  bytes[index] ^= 1
  #expect(throws: SealingError.cannotOpen) {
    try Sealer(pair.sam).open(SealedNote(bytes: bytes, shows: false))
  }
}

@Test func theWrongLengthOrNonsenseIsRefused() throws {
  let sam = Sealer(PhoneKeys())
  for bytes in [
    Data(), Data(count: 1023), Data(count: 1024), Data([1]) + Data(count: 1023), randomBytes(1024),
  ] {
    #expect(throws: SealingError.cannotOpen) {
      try sam.open(SealedNote(bytes: bytes, shows: false))
    }
  }
}

@Test func aNoteIsTakenOnce() throws {
  let pair = Pair()
  var inbox = Inbox()
  let notes = try pair.send(.said(.goodnight, night: night))
  #expect(try pair.receive(notes, inbox: &inbox).count == 1)
  #expect(try pair.receive(notes, inbox: &inbox).isEmpty)
  // Still once after the app has been closed and opened.
  inbox = try JSONDecoder().decode(Inbox.self, from: JSONEncoder().encode(inbox))
  #expect(try pair.receive(notes, at: noon + 86400, inbox: &inbox).isEmpty)
}

@Test func anOldNoteIsNotTaken() throws {
  let pair = Pair()
  let notes = try pair.send(.said(.goodnight, night: night))
  var inbox = Inbox()
  #expect(try pair.receive(notes, at: noon + 4 * 86400, inbox: &inbox).isEmpty)
  #expect(try pair.receive(notes, at: noon + 2 * 86400, inbox: &inbox).count == 1)
}

@Test func aNoteFromAClockFarAheadIsNotTaken() throws {
  let pair = Pair()
  var inbox = Inbox()
  let notes = try pair.send(.said(.goodnight, night: night), at: noon + 5 * 86400)
  #expect(try pair.receive(notes, inbox: &inbox).isEmpty)
}

@Test func aGiftsPiecesCanArriveInAnyOrderAndOverDays() throws {
  let pair = Pair()
  let gift = everyKind.first { if case .gift = $0 { true } else { false } }
  let notes = try pair.send(try #require(gift))
  #expect(notes.count > 1)
  #expect(notes.map(\.shows) == [true] + Array(repeating: false, count: notes.count - 1))
  var inbox = Inbox()
  for note in notes.reversed().dropLast() {
    #expect(try pair.receive([note], inbox: &inbox).isEmpty)
  }
  inbox = try JSONDecoder().decode(Inbox.self, from: JSONEncoder().encode(inbox))
  #expect(try pair.receive([notes[0]], at: noon + 86400, inbox: &inbox).first?.content == gift)
}

@Test func onlyGoToBedTurningInAndAGiftShowANotification() {
  let showing = everyKind.filter(\.shows).map { String(describing: $0).prefix { $0 != "(" } }
  // Turning in is answered twice over: yes and no go the same way.
  #expect(showing == ["said", "turnInAsk", "turnInAnswer", "turnInAnswer", "gift"])
}

@Test func nothingOutsideTheSealSaysWhoSentIt() throws {
  let pair = Pair()
  let first = try pair.send(.said(.goodnight, night: night))[0].bytes
  let second = try pair.send(.said(.goodnight, night: night))[0].bytes
  for key in [try pair.adit.publicKey(), try pair.sam.publicKey()] {
    #expect(first.range(of: key) == nil)
  }
  // Two of the same note share the version and nothing else.
  #expect(zip(first, second).dropFirst().filter { $0 == $1 }.count < 30)
}

/// A note must not say when it was written: its receiver would learn the sender was up then.
@Test func aNoteCarriesNoMomentOfWriting() throws {
  let pair = Pair()
  let early = try Sealer(pair.sam).open(pair.send(.said(.goodnight, night: night), at: noon)[0])
  let late = try Sealer(pair.sam).open(
    pair.send(.said(.goodnight, night: night), at: noon + 3599)[0])
  #expect(early.runsOut == late.runsOut)
  #expect(early.data.count == late.data.count)
}

@Test func theInvitationKeepsEverythingPrivateAfterTheHash() throws {
  let invitation = Invitation(
    look: look,
    box: BoxAddress(number: randomBytes(16).urlSafe, publicKey: try PhoneKeys().publicKey()),
    pass: WritePass(secret: randomBytes(32).urlSafe), timeZone: "America/Toronto", answer: secret)
  let link = try invitation.link(from: try #require(URL(string: "https://example.com/w")))
  #expect(Invitation(link: link) == invitation)
  let text = link.absoluteString
  let sent = String(text.prefix { $0 != "#" })
  #expect(sent == "https://example.com/w/hills/arch/blue")
  #expect(link.query() == nil)
}

@Test(arguments: [
  "https://example.com/w/hills/arch/blue", "https://example.com/w/hills/arch/blue#nonsense",
  "https://example.com/#e30", "https://example.com/w/hills/star/blue#e30",
])
func aBrokenLinkIsNoInvitation(text: String) throws {
  #expect(Invitation(link: try #require(URL(string: text))) == nil)
}

@Test func whatWasReadStaysUntilItsDone() throws {
  let pair = Pair()
  var inbox = Inbox()
  let got = try pair.receive(pair.send(.takeDown), inbox: &inbox)
  inbox = try JSONDecoder().decode(Inbox.self, from: JSONEncoder().encode(inbox))
  #expect(inbox.unread == got)
  inbox.done(Set(got.map(\.id)))
  #expect(inbox.unread.isEmpty)
}

@Test func whatFollowsAHelloIsHeardBeforeTheFriendsPartHasTakenItIn() throws {
  let pair = Pair()
  var inbox = Inbox()
  for note in try pair.send(try hello(from: pair.adit)) + pair.send(.timeZone("Europe/Paris")) {
    inbox.take(try Sealer(pair.sam).open(note), friends: [], invited: [secret], at: noon)
  }
  #expect(inbox.unread.count == 2)
}

/// Every place a note or a link has for text or bytes. A new one fails here until it's been looked at:
/// nothing a person typed may ever leave a phone, what they call a friend least of all.
@Test func nothingSentHasRoomForWordsAPersonTyped() throws {
  let keys = PhoneKeys()
  let box = BoxAddress(number: number, publicKey: try keys.publicKey())
  let pass = anyPass
  let samples: [NoteContent] =
    everyKind + [
      .hello(.init(box: box, pass: pass, look: look, timeZone: "Europe/Paris", answering: secret))
    ]
  let invitation = Invitation(look: look, box: box, pass: pass, timeZone: nil, answer: secret)

  let found = samples.reduce(into: places(invitation, "link")) { $0.formUnion(places($1, "note")) }
  #expect(
    found == [
      // Ids, keys and one-time secrets the app makes.
      "link.box.number", "link.box.publicKey", "link.pass.secret", "link.answer",
      "note.hello.box.number", "note.hello.box.publicKey", "note.hello.pass.secret",
      "note.hello.answering",
      // A time zone and a window's id, each checked below.
      "link.timeZone", "link.look.window.rawValue", "note.hello.timeZone",
      "note.hello.look.window.rawValue", "note.window.window.rawValue", "note.lend.0.rawValue",
      "note.gift.0.rawValue", "note.timeZone",
      // Apple's signed receipt.
      "note.gift.receipt",
      // The end of that receipt, and never more.
      "note.gotGift",
    ])

  let typed = "my name is Sam"
  var named = look
  named.window = WindowID(rawValue: typed)
  for content: NoteContent in [
    .timeZone(typed), .window(named), .lend(named.window, night: night),
    .gift(named.window, receipt: Data(), again: false),
    .gotGift(Data(repeating: 1, count: 33)),
    .hello(.init(box: box, pass: pass, look: look, timeZone: typed)),
    .hello(.init(box: box, pass: pass, look: named, timeZone: nil)),
  ] {
    #expect(throws: SealingError.notPlain) { _ = try Sealer.encode(content) }
  }
  let base = try #require(URL(string: "https://example.com/w"))
  let bad = Invitation(look: look, box: box, pass: pass, timeZone: typed, answer: secret)
  #expect(Invitation(link: try bad.link(from: base)) == nil)
  // What's written after the hash is those, and no more.
  let fragment = try #require(try invitation.link(from: base).fragment())
  let hidden = try JSONSerialization.jsonObject(with: try #require(Data(urlSafe: fragment)))
  #expect(Set((hidden as? [String: Any])?.keys.map { $0 } ?? []) == ["b", "k", "p", "s"])
}

/// The path to every piece of text or bytes in a value, set or not.
private func places(_ value: Any, _ path: String) -> Set<String> {
  if value is String || value is Data || type(of: value) == String?.self
    || type(of: value) == Data?.self
  {
    return [path]
  }
  let mirror = Mirror(reflecting: value)
  return mirror.children.reduce(into: []) { found, child in
    // An optional and the values of a case add no step of their own.
    let step = child.label.map { $0 == "some" ? path : "\(path).\($0)" } ?? path
    found.formUnion(places(child.value, step.replacing("..", with: ".")))
  }
}

@Test func aGiftSentAgainShowsNothing() throws {
  let notes = try Pair().send(
    .gift(look.window, receipt: Data(repeating: 7, count: 5000), again: true))
  #expect(notes.count > 1)
  #expect(!notes.contains { $0.shows })
}
