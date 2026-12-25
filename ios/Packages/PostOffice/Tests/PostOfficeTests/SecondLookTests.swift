import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

// Each test here states a promise and fails while the promise doesn't hold.

/// The server's four calls in memory, with its rule for versions, as post-office/src/calls.ts has it.
private final class Server: FakeServer {
  struct Box: Sendable {
    var version = 0
    var passes: [String] = []
    var alert: String?
    var widget: String?
    var notes: [Data] = []
  }
  private let boxes = Mutex<[String: Box]>([:])
  var only: Box? { boxes.withLock { $0.values.first } }
  func put(_ notes: [Data]) {
    boxes.withLock { boxes in for number in boxes.keys { boxes[number]?.notes += notes } }
  }
  /// As the sweep does to a box nobody has come by in 90 days.
  func eraseAll() { boxes.withLock { $0 = [:] } }

  private struct Asked: Decodable {
    var box: String
    var version: Int?
    var passes: [String]?
    var alert: String?
    var widget: String?
    var have: [String]?
  }

  func answers(_ path: String, body: Data, signature: String?) async throws -> Answer {
    let asked = try JSONDecoder().decode(Asked.self, from: body)
    let gone = Answer(status: 404, body: Data(#"{"error":"boxGone"}"#.utf8))
    return try boxes.withLock { boxes in
      var box = boxes[asked.box]
      switch path {
      case "/open":
        if box == nil, asked.passes == nil { return gone }
        let version = asked.version ?? 0
        if let box, version != box.version {
          struct There: Encodable {
            let version: Int
            let passes: [String]
          }
          let there = There(version: box.version, passes: box.passes)
          return Answer(status: 409, body: try JSONEncoder().encode(there))
        }
        var said = box ?? Box()
        said.version = version + 1
        said.passes = asked.passes ?? said.passes
        said.alert = asked.alert ?? said.alert
        said.widget = asked.widget ?? said.widget
        box = said
      case "/collect":
        guard box != nil else { return gone }
        box?.notes.removeAll { asked.have?.contains(Digest.of($0)) == true }
        boxes[asked.box] = box
        let notes = box?.notes.map { $0.base64EncodedString() } ?? []
        return Answer(status: 200, body: try JSONEncoder().encode(["notes": notes]))
      case "/close": box = nil
      default: break
      }
      boxes[asked.box] = box
      return Answer(status: 204, body: Data())
    }
  }
}

private let look = WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue)

private func phone(_ wire: any Wire, _ keys: any Safe, _ clock: Clock = Clock()) -> Post {
  Post(
    wire: wire, keys: keys, kept: MemorySafe(), links: links, now: { clock.now },
    calendar: { toronto }, pause: { _ in })
}

/// One person's two iPhones with the same box. The second's Keychain is a copy as it is now: iCloud is
/// behind or off, or this is an old backup put back.
private func twoIPhones(_ server: Server) async throws -> (current: Post, stale: Post) {
  let keys = MemorySafe()
  let current = phone(server, keys)
  _ = try await current.openBox(deliverTo: Data([1]))
  try await current.allow(pass)
  let copy = MemorySafe()
  copy.write(keys.read(Post.boxName), to: Post.boxName)
  return (current, phone(server, copy))
}

// MARK: the version

/// `invite` is refused as old, and its own tidying up then counts one higher and is taken, old list
/// and all. One tap.
@Test func aStaleIPhoneMakingALinkDoesNotLetSomeoneRemovedWriteAgain() async throws {
  let server = Server()
  let (current, stale) = try await twoIPhones(server)
  try await current.refuse(pass)
  #expect(server.only?.passes == [])
  _ = try? await stale.invite(look: look, timeZone: nil)
  #expect(server.only?.passes.contains(Digest.of(pass.secret)) == false)
}

@Test func aStaleIPhoneMakingALinkDoesNotCutOffANewFriend() async throws {
  let server = Server()
  let (current, stale) = try await twoIPhones(server)
  let friend = WritePass(secret: String(repeating: "f", count: 43))
  try await current.allow(friend)
  _ = try? await stale.invite(look: look, timeZone: nil)
  #expect(server.only?.passes.contains(Digest.of(friend.secret)) == true)
}

/// The other iPhone only said where its widget is, and that's enough to be ahead for good.
@Test func aPassCancelledOnThePhoneThatIsBehindIsStillCancelled() async throws {
  let server = Server()
  let (one, two) = try await twoIPhones(server)
  try await two.deliverWidgets(to: Data([2]))
  try? await one.refuse(pass)
  for _ in 0..<5 { _ = try? await one.read(friends: []) }
  #expect(server.only?.passes == [])
}

@Test func aBoxMadeAgainAfterMonthsAwayStillHasBothOfApplesAddresses() async throws {
  let server = Server()
  let clock = Clock()
  let phone = phone(server, MemorySafe(), clock)
  _ = try await phone.openBox(deliverTo: Data([1]))
  try await phone.deliverWidgets(to: Data([2]))
  server.eraseAll()
  clock.now = noon + 100 * 86400
  // A new address, a new pass or a link: whatever is said first makes the box, with only that in it.
  try await phone.allow(pass)
  _ = try await phone.read(friends: [])
  #expect(server.only?.alert == "01")
  #expect(server.only?.widget == "02")
}

// MARK: notes on two iPhones

/// Each iPhone tells the server to erase the pieces it has, and keeps them where the other can't see.
/// The same happens to someone who moves to a new iPhone between two pieces.
@Test func aGiftCollectedByTwoIPhonesIsNotLost() async throws {
  let server = Server()
  let keys = MemorySafe()
  let (one, two) = (phone(server, keys), phone(server, keys))
  let box = try await one.openBox(deliverTo: nil)
  let sam = PhoneKeys()
  let gift = NoteContent.gift(look.window, receipt: Data(repeating: 7, count: 3000), again: false)
  let pieces = try Sealer(sam).seal(gift, to: box.publicKey, at: noon).map(\.bytes)
  let friends: Set<Data> = [try sam.publicKey()]
  server.put(Array(pieces.prefix(2)))
  var got = try await one.read(friends: friends)
  server.put(Array(pieces.dropFirst(2)))
  got += try await two.read(friends: friends)
  got += try await one.read(friends: friends)
  #expect(got.map(\.content).contains(gift))
}

private func opened(_ server: Stub, by keys: PhoneKeys) throws -> [Opened] {
  try server.asked.filter { $0.path == "/leave" }.compactMap {
    let fields = try JSONSerialization.jsonObject(with: Data($0.fields.utf8)) as? [String: Any]
    guard let bytes = (fields?["note"] as? String).flatMap({ Data(base64Encoded: $0) }) else {
      return nil
    }
    return try? Sealer(keys).open(SealedNote(bytes: bytes, shows: false))
  }
}

/// "Something older never replaces something newer." The iPhone that started writing first counts from
/// lower, so whatever it says is older than the other's, for good. An old backup does the same.
@Test func whatIsWrittenLaterOnAnotherIPhoneCountsAsLater() async throws {
  let server = Stub()
  let keys = MemorySafe()
  let clock = Clock()
  let (old, new) = (phone(server, keys, clock), phone(server, keys, clock))
  _ = try await old.openBox(deliverTo: nil)
  let sam = PhoneKeys()
  let box = BoxAddress(number: somebody.number, publicKey: try sam.publicKey())
  let send = { (from: Post, content: NoteContent) in
    _ = try await from.send(content, to: box, pass: pass, notAfter: clock.now + 86400)
  }
  try await send(old, .takeDown)
  clock.now = noon + 30 * 86400
  // Only the iPhone that holds the box sends, so each is moved to first.
  _ = try await new.openBox(deliverTo: nil)
  try await send(new, .goesOutAt(TimeOfDay(23, 0)))
  clock.now = noon + 31 * 86400
  _ = try await old.openBox(deliverTo: nil)
  try await send(old, .goesOutAt(nil))
  let orders = try opened(server, by: sam).map(\.order)
  #expect(orders.count == 3)
  #expect(orders == orders.sorted())
}

// MARK: what a friend's phone is told

/// One count for everything written to anyone. Sam's own numbers skip by what went to others.
@Test func aFriendCannotCountWhatWasSentToOthers() async throws {
  let server = Stub()
  let phone = phone(server, MemorySafe())
  _ = try await phone.openBox(deliverTo: nil)
  let sam = PhoneKeys()
  let box = BoxAddress(number: somebody.number, publicKey: try sam.publicKey())
  let send = { (to: BoxAddress) in
    _ = try await phone.send(.takeDown, to: to, pass: pass, notAfter: noon + 86400)
  }
  try await send(box)
  for _ in 0..<3 { try await send(somebody) }
  try await send(box)
  let orders = try opened(server, by: sam).map(\.order)
  #expect(orders.count == 2)
  #expect(orders[1] - orders[0] == 1)
}

/// `isPlain` looks at the window and the time zone. A changed app can type into the rest.
@Test(arguments: ["number", "pass", "answering"])
func noTextSomeoneTypedIsTakenFromAFriend(place: String) throws {
  let adit = PhoneKeys()
  let sam = PhoneKeys()
  let typed = "words someone typed 🌙"
  let hello = NoteContent.hello(
    .init(
      box: BoxAddress(
        number: place == "number" ? typed : somebody.number, publicKey: try sam.publicKey()),
      pass: place == "pass" ? WritePass(secret: typed) : pass, look: look, timeZone: nil,
      answering: place == "answering" ? typed : nil))
  var inbox = Inbox()
  let taken = try? Sealer(sam).seal(hello, to: adit.publicKey(), at: noon).compactMap {
    inbox.take(try Sealer(adit).open($0), friends: [try sam.publicKey()], at: noon)
  }
  #expect(taken?.isEmpty ?? true)
}

@Test func noTextSomeoneTypedIsTakenFromALink() throws {
  let typed = "words someone typed"
  let link = try Invitation(
    look: look, box: BoxAddress(number: typed, publicKey: try PhoneKeys().publicKey()),
    pass: WritePass(secret: typed), timeZone: nil, answer: typed
  ).link(from: links)
  #expect(Invitation(link: link) == nil)
}
