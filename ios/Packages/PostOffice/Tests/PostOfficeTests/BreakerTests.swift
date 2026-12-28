import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

// Each test here states a promise and fails while the promise doesn't hold.

/// Which boxes are open, and with which passes. As much of the server as closing and leaving need.
private final class Boxes: FakeServer {
  private let state = Mutex<(open: [String: [String]], asked: [String])>(([:], []))
  var open: [String: [String]] { state.withLock { $0.open } }
  var asked: [String] { state.withLock { $0.asked } }

  func answers(_ path: String, body: Data, signature: String?) async throws -> Answer {
    let fields = try JSONSerialization.jsonObject(with: body) as? [String: Any] ?? [:]
    let box = fields["box"] as? String ?? ""
    let passes = fields["passes"] as? [String] ?? []
    return state.withLock { state in
      state.asked.append(path)
      switch path {
      case "/open":
        // `mostPasses` in post-office/src/limits.ts.
        guard passes.count <= 40 else { return Answer(status: 400, body: Data()) }
        state.open[box] = passes
      case "/close": state.open[box] = nil
      default:
        guard state.open[box] != nil else {
          return Answer(status: 404, body: Data(#"{"error":"boxGone"}"#.utf8))
        }
        if path == "/collect" { return Answer(status: 200, body: Data(#"{"notes":[]}"#.utf8)) }
      }
      return Answer(status: 204, body: Data())
    }
  }
}

/// A safe whose writes can be made to fail, as they do when the app is stopped or the phone is locked.
private final class Stuck: Safe {
  struct Shut: Error {}
  let under = MemorySafe()
  private let shut = Mutex(false)
  func set(_ value: Bool) { shut.withLock { $0 = value } }
  func read(_ name: String) throws -> Data? { under.read(name) }
  func names(startingWith prefix: String) throws -> [String] { under.names(startingWith: prefix) }
  func write(_ data: Data?, to name: String) throws {
    if shut.withLock({ $0 }) { throw Shut() }
    under.write(data, to: name)
  }
}

private func post(
  _ wire: any Wire, keys: any Safe, kept: any Safe = MemorySafe(), clock: Clock = Clock(),
  calendar: Calendar = toronto, pause: @escaping @Sendable (Int) async -> Void = { _ in }
) -> Post {
  Post(
    wire: wire, keys: keys, kept: kept, links: links, now: { clock.now }, calendar: { calendar },
    pause: pause)
}

private func collected(_ notes: [String]) throws -> Stub.Reply {
  .status(200, String(decoding: try JSONEncoder().encode(["notes": notes]), as: UTF8.self))
}

private let goodnight = NoteContent.said(.goodnight, night: Night(year: 2027, month: 1, day: 15))

// MARK: lost notes

/// The server takes base64 without its closing `==`. One such note from one friend stops the whole
/// answer being read, and the server has erased all of it.
@Test func oneFriendsOddNoteDoesNotLoseEveryoneElses() async throws {
  let server = Stub()
  let phone = Phone(server)
  let address = try await phone.post.openBox(deliverTo: nil)
  let honest = PhoneKeys()
  let good = try Sealer(honest).seal(goodnight, to: address.publicKey, at: noon)[0].bytes
  let odd = Data(count: SealedNote.length).base64EncodedString().replacing("=", with: "")
  server.reply(try collected([good.base64EncodedString(), odd]))
  let read = try? await phone.post.read(friends: [try honest.publicKey()])
  #expect(read?.map(\.content) == [goodnight])
}

@Test func aNoteThatWaitedIsStillTakenWhenItArrives() async throws {
  let server = Stub()
  let clock = Clock()
  let phone = Phone(server, clock: clock)
  _ = try await phone.post.openBox(deliverTo: nil)
  let sam = PhoneKeys()
  let box = BoxAddress(number: somebody.number, publicKey: try sam.publicKey())
  server.always(.offline)
  _ = try await phone.post.send(.takeDown, to: box, pass: pass, notAfter: noon + 7 * 86400)
  server.always(.status(204))
  clock.now = noon + 3 * 86400
  try await phone.post.retryAll()
  let bytes = try #require(try sentNotes(server).last)
  let opened = try Sealer(sam).open(SealedNote(bytes: bytes, shows: false))
  var inbox = Inbox()
  // It left as if all were well. Its seal had run out before it did.
  #expect(inbox.take(opened, friends: [opened.sender], at: clock.now) != nil)
}

private func sentNotes(_ server: Stub) throws -> [Data] {
  try server.asked.filter { $0.path == "/leave" }.compactMap {
    let fields = try JSONSerialization.jsonObject(with: Data($0.fields.utf8)) as? [String: Any]
    return (fields?["note"] as? String).flatMap { Data(base64Encoded: $0) }
  }
}

@Test func oneInvitationTooManyDoesNotStopNotesArriving() async throws {
  let phone = Phone(Boxes())
  _ = try await phone.post.openBox(deliverTo: nil)
  for _ in 0..<40 { try await phone.post.allow(WritePass(secret: randomBytes(32).urlSafe)) }
  try? await phone.post.allow(WritePass(secret: randomBytes(32).urlSafe))
  // Nobody's notes can be collected again until a pass is cancelled.
  await #expect(throws: Never.self) { _ = try await phone.post.collect() }
}

@Test func anAnswerToALinkIsHeard() async throws {
  let server = Stub()
  let phone = Phone(server)
  let address = try await phone.post.openBox(deliverTo: nil)
  let sam = PhoneKeys()
  let invitation = try await phone.post.invite(
    look: WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue),
    timeZone: nil)
  let hello = NoteContent.hello(
    .init(
      box: BoxAddress(number: somebody.number, publicKey: try sam.publicKey()), pass: pass,
      look: WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue),
      timeZone: "America/Toronto", answering: invitation.answer))
  let notes = try Sealer(sam).seal(hello, to: address.publicKey, at: noon)
  server.reply(try collected(notes.map { $0.bytes.base64EncodedString() }))
  // A hello in two pieces is taken only from a friend, and Sam isn't one yet.
  #expect(try await phone.post.read(friends: []).map(\.content) == [hello])
}

// MARK: awake

/// Paris at 12:30 am is still yesterday in UTC. The note goes at 8:00 am, as it should, and the day
/// inside its seal says it was written before 1:00 am.
@Test func aNoteHeldOvernightDoesNotSayItWasWrittenInTheNight() async throws {
  var paris = Calendar(identifier: .gregorian)
  paris.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
  let at = { (hour: Int, minute: Int) in
    paris.date(from: DateComponents(year: 2027, month: 1, day: 16, hour: hour, minute: minute))
      ?? noon
  }
  let server = Stub()
  // The box is opened by day, as it has to be.
  let clock = Clock(at(12, 0) - 86400)
  let phone = Phone(server, clock: clock, calendar: paris)
  _ = try await phone.post.openBox(deliverTo: nil)
  clock.now = at(0, 30)
  let sam = PhoneKeys()
  let box = BoxAddress(number: somebody.number, publicKey: try sam.publicKey())
  let late = at(23, 0)
  #expect(
    try await phone.post.send(.takeDown, to: box, pass: pass, notAfter: late) == .waiting)
  clock.now = at(8, 0)
  try await phone.post.retryAll()
  _ = try await phone.post.send(.takeDown, to: box, pass: pass, notAfter: late)
  let days = try sentNotes(server).map {
    try Sealer(sam).open(SealedNote(bytes: $0, shows: false)).runsOut
  }
  #expect(days.count == 2)
  #expect(Set(days).count == 1, "written at 12:30 am and at 8:00 am: \(days)")
}

/// Midnight comes after the third piece.
private final class LateGift: FakeServer {
  let clock = Clock(moment(1, 15, 23, 59))
  private let left = Mutex(0)
  var count: Int { left.withLock { $0 } }
  func answers(_ path: String, body: Data, signature: String?) async throws -> Answer {
    if path == "/leave",
      left.withLock({
        $0 += 1
        return $0
      }) == 3
    {
      clock.now = moment(1, 16, 0, 0)
    }
    return Answer(status: 204, body: Data())
  }
}

@Test func aGiftsPiecesStopAtMidnightAndTheRestGoOnceInTheMorning() async throws {
  let server = LateGift()
  let phone = Phone(server, clock: server.clock)
  _ = try await phone.post.openBox(deliverTo: nil)
  let gift = NoteContent.gift(WindowID(rawValue: "hills"), receipt: randomBytes(5000), again: false)
  let pieces = try Sealer(PhoneKeys()).seal(gift, to: somebody.publicKey, at: noon).count
  let sent = try await phone.post.send(
    gift, to: somebody, pass: pass, notAfter: moment(1, 17, 12))
  #expect(sent == .waiting)
  phone.clock.now = moment(1, 16, 4, 59).addingTimeInterval(59)
  try await phone.post.retryAll()
  #expect(server.count == 3)
  phone.clock.now = moment(1, 16, 5)
  try await phone.post.retryAll()
  #expect(server.count == pieces)
}

@Test(arguments: [
  Calendar.Identifier.buddhist, .chinese, .coptic, .ethiopicAmeteMihret, .hebrew, .islamicUmmAlQura,
  .japanese, .persian,
])
func theNightIsTheSameInEveryCalendar(kind: Calendar.Identifier) {
  var calendar = Calendar(identifier: kind)
  calendar.timeZone = toronto.timeZone
  for minute in 0..<1440 {
    let now = moment(1, 16, 0).addingTimeInterval(Double(minute) * 60)
    #expect(Post.mayGo(at: now, in: calendar) == (minute >= 300))
  }
}

// MARK: turning Friends off

/// Two iPhones, one iCloud Keychain that hasn't caught up yet.
private func twoPhones(_ server: Boxes) async throws -> (first: Post, second: Post) {
  let mine = MemorySafe()
  let first = post(server, keys: mine)
  _ = try await first.openBox(deliverTo: Data([1]))
  try await first.allow(pass)
  let copy = MemorySafe()
  copy.write(mine.read(Post.boxName), to: Post.boxName)
  return (first, post(server, keys: copy))
}

@Test func theOtherIPhoneDoesNotOpenTheClosedBoxAgain() async throws {
  let server = Boxes()
  let (first, second) = try await twoPhones(server)
  try await first.closeBox()
  #expect(server.open.isEmpty)
  _ = try? await second.collect()
  // Once iCloud erases the key there too, nobody can close this box.
  #expect(server.open.isEmpty)
}

@Test func theOtherIPhoneDoesNotBringBackACancelledPass() async throws {
  let server = Boxes()
  let (first, second) = try await twoPhones(server)
  try await first.refuse(pass)
  #expect(server.open.values.first == [])
  try await second.deliverWidgets(to: Data([2]))
  #expect(server.open.values.first == [])
}

@Test func theOtherIPhonesWaitingNotesStopToo() async throws {
  let server = Stub()
  let keys = MemorySafe()
  let first = post(server, keys: keys)
  let second = post(server, keys: keys)
  _ = try await first.openBox(deliverTo: nil)
  server.always(.offline)
  _ = try await second.send(.takeDown, to: somebody, pass: pass, notAfter: noon + 86400)
  server.always(.status(204))
  try await first.closeBox()
  let before = server.paths.count
  try await second.retryAll()
  #expect(server.paths.count == before, "\(server.paths.suffix(1)) after Friends was turned off")
}

@Test func stoppedHalfwayThroughTurningOffNothingLeavesAfterARestart() async throws {
  let server = Stub()
  let keys = MemorySafe()
  let kept = Stuck()
  let before = post(server, keys: keys, kept: kept)
  _ = try await before.openBox(deliverTo: nil)
  server.always(.offline)
  _ = try await before.send(.takeDown, to: somebody, pass: pass, notAfter: noon + 86400)
  // Closing is written down, and then the app is stopped before it erases what's waiting.
  kept.set(true)
  try? await before.closeBox()
  kept.set(false)
  server.always(.status(204))
  let count = server.paths.count
  try await post(server, keys: keys, kept: kept).retryAll()
  #expect(!server.paths.dropFirst(count).contains("/leave"))
}

@Test func turningOffWhileANoteIsBeingTriedAgainStopsIt() async throws {
  let server = Stub()
  let keys = MemorySafe()
  let turnOff = Mutex<(@Sendable () async -> Void)?>(nil)
  let phone = post(server, keys: keys) { _ in
    if let act = turnOff.withLock({ $0 }) { await act() }
  }
  _ = try await phone.openBox(deliverTo: nil)
  turnOff.withLock {
    $0 = {
      Task { try? await phone.closeBox() }
      while (try? await phone.box()) != .some(.none) { await Task.yield() }
    }
  }
  server.reply(.offline)
  let count = server.paths.count
  _ = try? await phone.send(.takeDown, to: somebody, pass: pass, notAfter: noon + 86400)
  #expect(server.paths.dropFirst(count).filter { $0 == "/leave" }.count == 1)
}

/// The server says 403 when someone else holds this number now, as a friend can after 90 days away.
@Test func aBoxThatIsNoLongerOursDoesNotKeepThePhoneTalkingForEver() async throws {
  let server = Stub()
  let phone = Phone(server)
  _ = try await phone.post.openBox(deliverTo: nil)
  server.always(.status(403, #"{"error":"refused"}"#))
  try? await phone.post.closeBox()
  let count = server.paths.count
  for _ in 0..<3 { _ = try? await phone.post.collect() }
  #expect(server.paths.count <= count + 1)
}

/// `offline` promises "as soon as the server can be reached". Here nothing was written down.
@Test func turningOffThatWasNotWrittenDownDoesNotLookLikeOneThatWas() async throws {
  let keys = Stuck()
  let phone = post(Boxes(), keys: keys)
  _ = try await phone.openBox(deliverTo: nil)
  keys.set(true)
  do {
    try await phone.closeBox()
    Issue.record("said it was closed")
  } catch {
    #expect(error != .offline)
  }
}

// MARK: a dishonest friend or server

/// Sam's phone keeps the 48 hours and the once-only by its own clock, so a clock set ahead and back
/// forgets what was taken.
@Test func aNoteGivenAgainAfterTheClockWasTurnedIsNotTakenTwice() throws {
  let sam = PhoneKeys()
  let adit = PhoneKeys()
  let friends: Set<Data> = [try adit.publicKey()]
  let note = try Sealer(sam).open(
    Sealer(adit).seal(goodnight, to: sam.publicKey(), at: noon)[0])
  let other = try Sealer(sam).open(
    Sealer(adit).seal(.takeDown, to: sam.publicKey(), at: noon)[0])
  var inbox = Inbox()
  #expect(inbox.take(note, friends: friends, at: noon) != nil)
  _ = inbox.take(other, friends: friends, at: noon + 5 * 86400)
  #expect(inbox.take(note, friends: friends, at: noon) == nil)
}

/// A friend's own pass carries a hello from a second, invented person, with no link out at all. Nothing
/// `read` hands back says which pass or link brought it.
@Test func aHelloIsNotHeardWhenNobodyWasInvited() async throws {
  let server = Stub()
  let phone = Phone(server)
  let address = try await phone.post.openBox(deliverTo: nil)
  let friend = PhoneKeys()
  let invented = PhoneKeys()
  try await phone.post.allow(pass)
  let hello = NoteContent.hello(
    .init(
      box: BoxAddress(number: somebody.number, publicKey: try invented.publicKey()),
      pass: pass, look: WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue),
      timeZone: nil))
  let note = try Sealer(invented).seal(hello, to: address.publicKey, at: noon)[0]
  server.reply(try collected([note.bytes.base64EncodedString()]))
  #expect(try await phone.post.read(friends: [try friend.publicKey()]).isEmpty)
}

/// Whoever runs the server sees `shows`. An ask always shows, so the answer's bit is the answer.
@Test func theServerCannotTellYesFromNo() {
  let night = Night(year: 2027, month: 1, day: 15)
  #expect(
    NoteContent.turnInAnswer(yes: true, at: noon, night: night).shows
      == NoteContent.turnInAnswer(yes: false, at: noon, night: night).shows)
}

@Test func aServerWithAnAbsurdClockDoesNotStopTheApp() async {
  await #expect(processExitsWith: .success) {
    let server = Stub()
    server.always(.status(401, #"{"error":"stale","now":1e300}"#))
    _ = try? await Phone(server).post.openBox(deliverTo: nil)
  }
}
