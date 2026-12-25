import Foundation
import Promises
import Sealing
import Testing

@testable import PostOffice

// Each test here states a promise and fails while the promise doesn't hold, but for those marked held.

private func newPass() -> WritePass { WritePass(secret: randomBytes(32).urlSafe) }
private let look = WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue)

private func iPhone(_ office: ManyBoxes, _ keys: any Safe, _ clock: Clock = Clock()) -> Post {
  Post(
    wire: office, keys: keys, kept: MemorySafe(), links: links, now: { clock.now },
    calendar: { toronto }, pause: { _ in })
}

/// iCloud bringing one iPhone's items to another, or only those that have come so far.
private func bring(
  _ from: MemorySafe, to other: MemorySafe, but missing: String = "nothing"
) {
  for name in from.names(startingWith: "") where !name.hasPrefix(missing) {
    other.write(from.read(name), to: name)
  }
}

/// Someone's phone, as far as answering a link goes.
private struct Person {
  let keys = PhoneKeys()
  let pass = newPass()
  func answer(_ link: Invitation, _ office: ManyBoxes, at now: Date = noon) async throws
    -> NoteContent
  {
    let hello = NoteContent.hello(
      .init(
        box: BoxAddress(number: somebody.number, publicKey: try keys.publicKey()), pass: pass,
        look: look, timeZone: nil, answering: link.answer))
    try await say(hello, in: link.box, link.pass, office, at: now)
    return hello
  }
  func say(
    _ content: NoteContent, in box: BoxAddress, _ pass: WritePass, _ office: ManyBoxes,
    at now: Date = noon
  ) async throws {
    for note in try Sealer(keys).seal(content, to: box.publicKey, at: now) {
      let body = [
        "box": box.number, "pass": pass.secret, "note": note.bytes.base64EncodedString(),
      ]
      _ = try await office.post("/leave", body: JSONEncoder().encode(body), signature: nil)
    }
  }
}

// MARK: a friend who wasn't removed

/// A new iPhone made its own box while iCloud was late, and someone became a friend there. Then the
/// older box's keys come, and that one alone is used: this friend writes to a box nobody collects.
@Test func aFriendMadeBeforeTheOldKeysCameIsKept() async throws {
  let office = ManyBoxes()
  let clock = Clock()
  let old = MemorySafe()
  _ = try await iPhone(office, old, clock).openBox(deliverTo: nil)
  clock.now = noon + 3600
  let fresh = MemorySafe()
  let new = iPhone(office, fresh, clock)
  let box = try await new.openBox(deliverTo: nil)
  let friend = Person()
  let theirs = newPass()
  try await new.allow(theirs)
  bring(old, to: fresh, but: Post.boxName)
  try await friend.say(.takeDown, in: box, theirs, office)
  let got = try await new.read(friends: [try friend.keys.publicKey()])
  #expect(got.map(\.content) == [.takeDown])
}

/// The keys have come to a new iPhone and the link hasn't. The answer is thrown away at both ends, and
/// the person who answered believes they're friends.
@Test func anAnswerThatCameBeforeItsLinkIsKept() async throws {
  let office = ManyBoxes()
  let keys = MemorySafe()
  let one = iPhone(office, keys)
  _ = try await one.openBox(deliverTo: nil)
  let link = try await one.invite(look: look, timeZone: nil)
  let answer = try await Person().answer(link, office)
  let fresh = MemorySafe()
  bring(keys, to: fresh, but: "post.link.")
  let two = iPhone(office, fresh)
  _ = try await two.openBox(deliverTo: nil)
  _ = try await two.read(friends: [])
  bring(keys, to: fresh, but: Post.boxName)
  #expect(try await two.read(friends: []).map(\.content) == [answer])
}

/// Answered in time, and the app opened the next morning.
@Test func anAnswerSentOnTheLinksLastDayIsHeardTheDayAfter() async throws {
  let office = ManyBoxes()
  let clock = Clock()
  let phone = iPhone(office, MemorySafe(), clock)
  _ = try await phone.openBox(deliverTo: nil)
  let link = try await phone.invite(look: look, timeZone: nil)
  clock.now = noon + 6 * 86400
  let answer = try await Person().answer(link, office, at: clock.now)
  clock.now += 86400
  #expect(try await phone.read(friends: []).map(\.content) == [answer])
}

// MARK: someone removed

/// They answered a second link. Its pass was cancelled as answered, and the app stopped before `done`.
/// The first word on a pass stands, so the removal that follows doesn't mark that link as ended by it.
@Test func aHelloHeldFromSomeoneRemovedIsNotHandedOverAgain() async throws {
  let office = ManyBoxes()
  let phone = iPhone(office, MemorySafe())
  _ = try await phone.openBox(deliverTo: nil)
  let theirs = newPass()
  try await phone.allow(theirs)
  let link = try await phone.invite(look: look, timeZone: nil)
  _ = try await Person().answer(link, office)
  #expect(try await phone.read(friends: []).count == 1)
  try await phone.refuse(link.pass)
  try await phone.refuse(theirs)
  #expect(try await phone.read(friends: []).isEmpty)
}

/// Held: removed, invited again, removed again.
@Test func removedInvitedAndRemovedAgain() async throws {
  let office = ManyBoxes()
  let phone = iPhone(office, MemorySafe())
  let box = try await phone.openBox(deliverTo: nil)
  let person = Person()
  let friends: Set<Data> = [try person.keys.publicKey()]
  var passes: [WritePass] = []
  for _ in 0..<3 {
    let link = try await phone.invite(look: look, timeZone: nil)
    let answer = try await person.answer(link, office)
    let got = try await phone.read(friends: [])
    #expect(got.map(\.content) == [answer])
    passes.append(newPass())
    try await phone.allow(passes[passes.count - 1])
    try await phone.refuse(link.pass)
    try await phone.done(Set(got.map(\.id)))
    try await person.say(.takeDown, in: box, passes[passes.count - 1], office)
    let said = try await phone.read(friends: friends)
    #expect(said.count == 1)
    try await phone.done(Set(said.map(\.id)))
    let other = try await phone.invite(look: look, timeZone: nil)
    try await phone.refuse(passes[passes.count - 1])
    #expect(office.box(box.number)?.passes == [])
    for pass in passes + [other.pass] { try await person.say(.takeDown, in: box, pass, office) }
    _ = try await person.answer(other, office)
    #expect(try await phone.read(friends: []).isEmpty)
  }
}

// MARK: the night, and the server

/// Held: at 1:00 am a removal goes alone, with the links it ends.
@Test func aRemovalAtOneInTheMorningGoesAlone() async throws {
  let office = ManyBoxes()
  let clock = Clock(moment(1, 15, 20))
  let phone = iPhone(office, MemorySafe(), clock)
  let box = try await phone.openBox(deliverTo: Data([1]))
  let (feared, friend) = (newPass(), newPass())
  try await phone.allow(feared)
  try await phone.allow(friend)
  let link = try await phone.invite(look: look, timeZone: nil)
  clock.now = moment(1, 16, 1)
  let before = office.asked.count
  try? await phone.allow(newPass())
  try? await phone.deliverWidgets(to: Data([9]))
  #expect(office.asked.count == before)
  try await phone.refuse(feared)
  _ = try await phone.read(friends: [])
  let asked = office.asked.dropFirst(before)
  #expect(asked.map(\.path) == ["/open"])
  #expect(asked.allSatisfy { !$0.body.contains("widget") && !$0.body.contains("alert") })
  #expect(asked.first?.body.contains(Digest.of(link.pass.secret)) == true)
  #expect(office.box(box.number)?.passes == [Digest.of(friend.secret)])
}

/// Nobody was removed: a link was only asked for, in the night.
@Test func aLinkThatCouldNotBeMadeAtNightAsksNothingOfTheServer() async throws {
  let office = ManyBoxes()
  let clock = Clock(moment(1, 15, 20))
  let phone = iPhone(office, MemorySafe(), clock)
  _ = try await phone.openBox(deliverTo: nil)
  clock.now = moment(1, 16, 1)
  let before = office.asked.count
  _ = try? await phone.invite(look: look, timeZone: nil)
  _ = try await phone.read(friends: [])
  #expect(office.asked.count == before)
}

/// "Turning Friends off erases it." A new box is told of everyone the old one removed, and that says
/// both belong to one person.
@Test func aNewBoxSaysNothingOfTheOldOne() async throws {
  let office = ManyBoxes()
  let phone = iPhone(office, MemorySafe())
  _ = try await phone.openBox(deliverTo: nil)
  let feared = newPass()
  try await phone.allow(feared)
  try await phone.refuse(feared)
  try await phone.closeBox()
  let before = office.asked.count
  _ = try await phone.openBox(deliverTo: nil)
  #expect(
    office.asked.dropFirst(before).allSatisfy { !$0.body.contains(Digest.of(feared.secret)) })
}

/// Held: two iPhones that never hear of each other's items settle, and stop saying anything.
@Test func twoIPhonesWithDifferentListsSettle() async throws {
  let office = ManyBoxes()
  let keys = MemorySafe()
  let one = iPhone(office, keys)
  let box = try await one.openBox(deliverTo: Data([1]))
  let shared = newPass()
  try await one.allow(shared)
  let others = MemorySafe()
  bring(keys, to: others)
  let two = iPhone(office, others)
  _ = try await two.openBox(deliverTo: Data([2]))
  let (first, second) = (newPass(), newPass())
  try await one.allow(first)
  try await two.allow(second)
  try await one.refuse(shared)
  for _ in 0..<3 {
    _ = try await two.read(friends: [])
    _ = try await one.read(friends: [])
  }
  let before = office.asked.filter { $0.path == "/open" }.count
  for _ in 0..<5 {
    _ = try await two.read(friends: [])
    _ = try await one.read(friends: [])
  }
  #expect(office.asked.filter { $0.path == "/open" }.count == before)
  #expect(
    Set(office.box(box.number)?.passes ?? []) == [
      Digest.of(first.secret), Digest.of(second.secret),
    ])
  #expect(try await two.isCancelled(shared))
}

/// Two iPhones, and iCloud late. One removes someone; the other had just given them a link the first
/// hasn't heard of. The removal ends every waiting link, so it has to end this one once it's known.
@Test func aLinkFromTheOtherIPhoneEndsWithTheRemovalToo() async throws {
  let office = ManyBoxes()
  let keys = MemorySafe()
  let one = iPhone(office, keys)
  _ = try await one.openBox(deliverTo: nil)
  let theirs = newPass()
  try await one.allow(theirs)
  let others = MemorySafe()
  bring(keys, to: others)
  let two = iPhone(office, others)
  _ = try await two.openBox(deliverTo: nil)
  let link = try await two.invite(look: look, timeZone: nil)
  try await one.refuse(theirs)
  bring(keys, to: others, but: Post.boxName)
  _ = try await two.read(friends: [])
  #expect(try await two.isCancelled(theirs))
  _ = try await Person().answer(link, office)
  #expect(try await two.read(friends: []).isEmpty)
}

/// The keys and friends have come to a new iPhone, the box's own item hasn't. A removal at 1:00 am still
/// has to reach the server then, or they can go on making this phone light up until morning.
@Test func aRemovalAtNightIsSentThoughTheBoxItemHasNotCome() async throws {
  let office = ManyBoxes()
  let clock = Clock(moment(1, 15, 20))
  let keys = MemorySafe()
  let one = iPhone(office, keys, clock)
  let box = try await one.openBox(deliverTo: nil)
  let theirs = newPass()
  try await one.allow(theirs)
  let others = MemorySafe()
  bring(keys, to: others, but: Post.boxName)
  let two = iPhone(office, others, clock)
  clock.now = moment(1, 16, 1)
  try? await two.refuse(theirs)
  #expect(office.box(box.number)?.passes == [])
}
