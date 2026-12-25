import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

// Moving Friends from one iPhone to another. Each test states a promise. The rarer ones
// that don't hold yet are marked as known.

/// `ManyBoxes` behind the server's rule for who holds a box. It can lose its answer to a move, or keep
/// an answer back until told.
private final class Holders: FakeServer {
  private struct State {
    var marks: [String: String] = [:]
    var cancelled: [String: Set<String>] = [:]
    var spent: [String: [String: Int]] = [:]
    var losing = false
    var afterOpen: (@Sendable () async -> Void)?
  }
  struct Lost: Error {}
  let boxes = ManyBoxes()
  private let state = Mutex(State())
  func loseMoves(_ now: Bool) { state.withLock { $0.losing = now } }
  /// Runs once, after the next `/open` is done here and before its answer is on the phone.
  func beforeAnswering(_ work: @escaping @Sendable () async -> Void) {
    state.withLock { $0.afterOpen = work }
  }
  func mark(_ number: String) -> String? { state.withLock { $0.marks[number] } }

  private struct Asked: Decodable {
    var box: String
    var holder: String?
    var take: Bool?
    var cancelled: [String]?
    var spent: [String: Int]?
  }
  private struct Everything: Encodable {
    var passes: [String]
    var version: Int
    var cancelled: [String]
    var spent: [String: Int]
  }

  func answers(_ path: String, body: Data, signature: String?) async throws -> Answer {
    let asked = try JSONDecoder().decode(Asked.self, from: body)
    guard path != "/leave" else {
      return try await boxes.post(path, body: body, signature: signature)
    }
    let take = asked.take == true
    let held = state.withLock { state in
      if !take, let mark = state.marks[asked.box], mark != asked.holder { return true }
      if let holder = asked.holder { state.marks[asked.box] = holder }
      state.cancelled[asked.box, default: []].formUnion(asked.cancelled ?? [])
      state.spent[asked.box, default: [:]].merge(asked.spent ?? [:]) { first, _ in first }
      return false
    }
    if held { return Answer(status: 409, body: Data(#"{"error":"elsewhere"}"#.utf8)) }
    if path == "/open", take, let box = boxes.box(asked.box) {
      if state.withLock({ $0.losing }) { throw Lost() }
      let (gone, links) = state.withLock {
        ($0.cancelled[asked.box, default: []], $0.spent[asked.box, default: [:]])
      }
      let all = Everything(
        passes: box.passes.filter { !gone.contains($0) && links[$0] == nil }, version: box.version,
        cancelled: Array(gone), spent: links)
      return Answer(status: 200, body: try JSONEncoder().encode(all))
    }
    let answer = try await boxes.post(path, body: body, signature: signature)
    if path == "/open" {
      let work = state.withLock { state in
        defer { state.afterOpen = nil }
        return state.afterOpen
      }
      await work?()
    }
    return answer
  }
}

private func newPass() -> WritePass { WritePass(secret: randomBytes(32).urlSafe) }
private let look = WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue)

private struct IPhone: Sendable {
  let keys = MemorySafe()
  let post: Post
  init(_ wire: any Wire, _ clock: Clock) {
    post = Post(
      wire: wire, keys: keys, kept: MemorySafe(), links: links, now: { clock.now },
      calendar: { toronto }, pause: { _ in })
  }
  func open() async throws -> BoxAddress {
    try await post.openBox(deliverTo: nil, after: .startFresh)
  }
}

/// What iCloud brings. With `over` false an item that's already there stays as it is.
private func bring(
  _ from: IPhone, to other: IPhone, only prefix: String = "", over: Bool = true
) {
  for name in from.keys.names(startingWith: prefix) where over || other.keys.read(name) == nil {
    other.keys.write(from.keys.read(name), to: name)
  }
}

private struct Person {
  let keys = PhoneKeys()
  func answer(_ link: Invitation, _ wire: any Wire, at now: Date = noon) async throws
    -> NoteContent
  {
    let hello = NoteContent.hello(
      .init(
        box: BoxAddress(number: somebody.number, publicKey: try keys.publicKey()),
        pass: newPass(), look: look, timeZone: nil, answering: link.answer))
    try await say(hello, in: link.box, link.pass, wire, at: now)
    return hello
  }
  func say(
    _ content: NoteContent, in box: BoxAddress, _ pass: WritePass, _ wire: any Wire,
    at now: Date = noon
  ) async throws {
    for note in try Sealer(keys).seal(content, to: box.publicKey, at: now) {
      let body = [
        "box": box.number, "pass": pass.secret, "note": note.bytes.base64EncodedString(),
      ]
      _ = try await wire.post("/leave", body: JSONEncoder().encode(body), signature: nil)
    }
  }
}

/// Someone answered a link and became a friend, so that link's own pass is cancelled.
private func befriend(_ phone: IPhone, _ wire: any Wire) async throws -> WritePass {
  let link = try await phone.post.invite(look: look, timeZone: nil)
  _ = try await Person().answer(link, wire)
  let got = try await phone.post.read(friends: [])
  #expect(got.count == 1)
  let pass = newPass()
  try await phone.post.allow(pass)
  try await phone.post.refuse(link.pass)
  try await phone.post.done(Set(got.map(\.id)))
  return pass
}

// MARK: one ordinary move. Waiting for iCloud ends as soon as the keys are there.

/// The server names cancelled links and removed people in one list, so a used link counts here as
/// someone removed, and an answer to another link is thrown away.
@Test func anAnswerWaitingDuringAMoveIsHeard() async throws {
  let server = Holders()
  let clock = Clock()
  let (old, new) = (IPhone(server, clock), IPhone(server, clock))
  _ = try await old.open()
  _ = try await befriend(old, server)
  let link = try await old.post.invite(look: look, timeZone: nil)
  let answer = try await Person().answer(link, server)
  bring(old, to: new, only: "post.keys.")
  _ = try await new.open()
  _ = try await new.post.read(friends: [])
  bring(old, to: new, over: false)
  #expect(try await new.post.read(friends: []).map(\.content) == [answer])
}

/// The same count, too high when a link is made and right again once iCloud has brought the rest: the
/// next removal doesn't end that link.
@Test func aRemovalAfterAMoveEndsTheLinksMadeSince() async throws {
  let server = Holders()
  let clock = Clock()
  let (old, new) = (IPhone(server, clock), IPhone(server, clock))
  _ = try await old.open()
  let theirs = try await befriend(old, server)
  bring(old, to: new, only: "post.keys.")
  _ = try await new.open()
  let link = try await new.post.invite(look: look, timeZone: nil)
  bring(old, to: new, only: "post.removed.")
  try await new.post.refuse(theirs)
  _ = try await Person().answer(link, server)
  #expect(try await new.post.read(friends: []).isEmpty)
}

// MARK: rarer

/// The old iPhone hasn't heard. At night it can't ask, so it writes down that Friends is off, and
/// only then hears it has moved. iCloud takes "off" to the new iPhone, which closes the box.
@Test func turningFriendsOffOnTheOldIPhoneAtNightLeavesTheNewOneAlone() async throws {
  let server = Holders()
  let clock = Clock(moment(1, 15, 20))
  let (old, new) = (IPhone(server, clock), IPhone(server, clock))
  let box = try await old.open()
  try await old.post.allow(newPass())
  bring(old, to: new)
  _ = try await new.open()
  clock.now = moment(1, 16, 1)
  await #expect(throws: PostError.movedAway) { try await old.post.closeBox() }
  bring(old, to: new, only: "post.off.")
  clock.now = moment(1, 16, 9)
  _ = try await new.post.read(friends: [])
  #expect(server.boxes.box(box.number) != nil)
  #expect(try await new.post.friendsHere() == .here)
}

/// An answer to the old iPhone lands after the move, and it writes its copy last.
@Test func theOldIPhonesLastWordDoesNotStopTheNewOne() async throws {
  let server = Holders()
  let clock = Clock()
  let (old, new) = (IPhone(server, clock), IPhone(server, clock))
  _ = try await old.open()
  bring(old, to: new)
  server.beforeAnswering { _ = try? await new.open() }
  try? await old.post.allow(newPass())
  bring(old, to: new)
  _ = try await old.post.read(friends: [])
  let here = try await new.post.friendsHere()
  withKnownIssue("Tapping again puts it right") {
    #expect(here == .here)
  }
}

/// The server moved the box and the answer never came. Neither iPhone believes it holds it.
@Test func aMoveWhoseAnswerWasLostLeavesOneIPhoneHoldingTheBox() async throws {
  let server = Holders()
  let clock = Clock()
  let (old, new) = (IPhone(server, clock), IPhone(server, clock))
  _ = try await old.open()
  bring(old, to: new)
  server.loseMoves(true)
  await #expect(throws: PostError.offline) { _ = try await new.open() }
  server.loseMoves(false)
  _ = try await old.post.read(friends: [])
  _ = try await new.post.read(friends: [])
  let here = [try await old.post.friendsHere(), try await new.post.friendsHere()]
  withKnownIssue("Tapping again on either puts it right") {
    #expect(here.contains(.here))
  }
}

/// Taken from the server and not yet `done` when Friends moved.
@Test func anAnswerTheOldIPhoneHadTakenIsNotLostInAMove() async throws {
  let server = Holders()
  let clock = Clock()
  let (old, new) = (IPhone(server, clock), IPhone(server, clock))
  _ = try await old.open()
  let link = try await old.post.invite(look: look, timeZone: nil)
  let answer = try await Person().answer(link, server)
  #expect(try await old.post.read(friends: []).map(\.content) == [answer])
  bring(old, to: new)
  _ = try await new.open()
  let heard =
    try await old.post.read(friends: []) + (try await new.post.read(friends: []))
  #expect(heard.map(\.content) == [answer])
}

/// Not `done`, it stays at the server however often it's read; once done, it's erased.
@Test func aNoteStaysAtTheServerUntilItIsDone() async throws {
  let server = Holders()
  let clock = Clock()
  let phone = IPhone(server, clock)
  let box = try await phone.open()
  let link = try await phone.post.invite(look: look, timeZone: nil)
  let answer = try await Person().answer(link, server)
  var got: [Received] = []
  for _ in 0..<3 {
    got = try await phone.post.read(friends: [])
    #expect(got.map(\.content) == [answer])
    #expect(server.boxes.box(box.number)?.notes.isEmpty == false)
  }
  try await phone.post.done(Set(got.map(\.id)))
  #expect(server.boxes.box(box.number)?.notes.isEmpty == true)
}

// MARK: held

@Test func movingBackAndForthKeepsFriendsAndRemovals() async throws {
  let server = Holders()
  let clock = Clock()
  let (one, two) = (IPhone(server, clock), IPhone(server, clock))
  let box = try await one.open()
  let (friend, feared) = (newPass(), newPass())
  try await one.post.allow(friend)
  try await one.post.allow(feared)
  bring(one, to: two)
  try await one.post.refuse(feared)
  for turn in 0..<12 {
    let (from, to) = turn.isMultiple(of: 2) ? (one, two) : (two, one)
    let link = try await from.post.invite(look: look, timeZone: nil)
    _ = try await to.open()
    #expect(try await from.post.read(friends: []).isEmpty)
    #expect(try await from.post.friendsHere() == .elsewhere)
    #expect(try await to.post.friendsHere() == .here)
    #expect(try await to.post.isCancelled(feared))
    bring(from, to: to, only: "post.link.")
    bring(from, to: to, only: "post.friend.")
    _ = try await to.post.read(friends: [])
    #expect(server.boxes.box(box.number)?.passes == [Digest.of(friend.secret)])
    _ = try await Person().answer(link, server)
    #expect(try await to.post.read(friends: []).isEmpty)
  }
}

@Test func twoMovesAtOnceEndWithOneHolder() async throws {
  for _ in 0..<20 {
    let server = Holders()
    let clock = Clock()
    let first = IPhone(server, clock)
    let (one, two) = (IPhone(server, clock), IPhone(server, clock))
    let box = try await first.open()
    let friend = newPass()
    try await first.post.allow(friend)
    bring(first, to: one)
    bring(first, to: two)
    async let left = try? one.open()
    async let right = try? two.open()
    _ = await (left, right)
    var holding = 0
    for phone in [first, one, two] {
      _ = try await phone.post.read(friends: [])
      if try await phone.post.friendsHere() == .here { holding += 1 }
    }
    #expect(holding == 1)
    #expect(server.boxes.box(box.number)?.passes == [Digest.of(friend.secret)])
  }
}

@Test func startingFreshOnBothLeavesTheNewerBox() async throws {
  let server = Holders()
  let clock = Clock()
  let (one, two) = (IPhone(server, clock), IPhone(server, clock))
  let first = try await one.open()
  clock.now += 60
  let second = try await two.open()
  let friend = newPass()
  try await two.post.allow(friend)
  bring(one, to: two, over: false)
  bring(two, to: one, only: "post.keys.")
  for _ in 0..<2 {
    _ = try await one.post.read(friends: [])
    _ = try await two.post.read(friends: [])
  }
  #expect(server.boxes.box(first.number) == nil)
  #expect(server.boxes.box(second.number)?.passes == [Digest.of(friend.secret)])
  #expect(try await two.post.friendsHere() == .here)
}

/// Stopped after the friend was taken in and before `done`: the next iPhone hears the hello too.
@Test func anAnswerAlreadyActedOnAndNotDoneStillMoves() async throws {
  let server = Holders()
  let clock = Clock()
  let (old, new) = (IPhone(server, clock), IPhone(server, clock))
  _ = try await old.open()
  let link = try await old.post.invite(look: look, timeZone: nil)
  let answer = try await Person().answer(link, server)
  #expect(try await old.post.read(friends: []).map(\.content) == [answer])
  try await old.post.allow(newPass())
  try await old.post.refuse(link.pass)
  bring(old, to: new)
  _ = try await new.open()
  #expect(try await new.post.read(friends: []).map(\.content) == [answer])
}
