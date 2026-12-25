import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

// Each test here states a promise and fails while the promise doesn't hold.

/// The server's rules for passes, as post-office/src/open.ts has them.
private final class Office: FakeServer {
  private struct State {
    var box: (version: Int, passes: [String])?
    var cancelled: Set<String> = []
    var closed = false
    var down = false
    var notes: [Data] = []
  }
  private let state = Mutex(State())
  var passes: [String]? { state.withLock { $0.box?.passes } }
  /// As the sweep does to a box nobody comes by.
  func erase() { state.withLock { $0.box = nil } }
  func goDown(_ now: Bool) { state.withLock { $0.down = now } }
  func put(_ notes: [SealedNote]) { state.withLock { $0.notes += notes.map(\.bytes) } }

  struct Offline: Error {}
  private struct Said: Encodable {
    var version: Int?
    var passes: [String]?
    var cancelled: [String]?
  }
  private struct Asked: Decodable {
    var version: Int?
    var passes: [String]?
    var cancelled: [String]?
    var have: [String]?
  }

  func answers(_ path: String, body: Data, signature: String?) async throws -> Answer {
    let asked = try JSONDecoder().decode(Asked.self, from: body)
    return try state.withLock { state in
      if state.down { throw Offline() }
      switch path {
      case "/collect":
        guard state.box != nil else {
          return Answer(status: 404, body: Data(#"{"error":"boxGone"}"#.utf8))
        }
        state.notes.removeAll { asked.have?.contains(Digest.of($0)) == true }
        let notes = state.notes.map { $0.base64EncodedString() }
        return Answer(status: 200, body: try JSONEncoder().encode(["notes": notes]))
      case "/close":
        state.box = nil
        state.closed = true
      case "/open":
        if state.closed { return Answer(status: 410, body: Data(#"{"error":"closed"}"#.utf8)) }
        guard let version = asked.version, let passes = asked.passes, passes.count <= 40 else {
          return Answer(status: 400, body: Data())
        }
        state.cancelled.formUnion(asked.cancelled ?? [])
        state.box?.passes.removeAll { state.cancelled.contains($0) }
        let dead = passes.filter { state.cancelled.contains($0) }
        var said = Said(cancelled: dead.isEmpty ? nil : dead)
        if let box = state.box, box.version != version {
          said.version = box.version
          said.passes = box.passes
          return Answer(status: 409, body: try JSONEncoder().encode(said))
        }
        state.box = (version + 1, passes.filter { !state.cancelled.contains($0) })
        if !dead.isEmpty { return Answer(status: 200, body: try JSONEncoder().encode(said)) }
      default: break
      }
      return Answer(status: 204, body: Data())
    }
  }
}

private func newPass() -> WritePass { WritePass(secret: randomBytes(32).urlSafe) }
private let look = WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue)

private func iPhone(_ office: Office, _ keys: any Safe, kept: any Safe = MemorySafe()) -> Post {
  Post(
    wire: office, keys: keys, kept: kept, links: links, now: { noon }, calendar: { toronto },
    pause: { _ in })
}

private func copy(_ safe: MemorySafe, into other: MemorySafe = MemorySafe()) -> MemorySafe {
  for name in safe.names(startingWith: "") { other.write(safe.read(name), to: name) }
  return other
}

// MARK: someone removed

/// iCloud Keychain is off. The old iPhone has nothing new to say, so it asks only for its notes, and
/// goes on showing and writing to someone who was removed.
@Test func anOldIPhoneLearnsOfARemovalWithoutAnythingToSay() async throws {
  let office = Office()
  let keys = MemorySafe()
  let old = iPhone(office, keys)
  _ = try await old.openBox(deliverTo: Data([1]))
  let feared = newPass()
  try await old.allow(feared)
  let current = iPhone(office, copy(keys))
  _ = try await current.openBox(deliverTo: Data([2]))
  try await current.refuse(feared)
  _ = try await old.openBox(deliverTo: Data([1]))
  _ = try await old.read(friends: [])
  #expect(try await old.isCancelled(feared))
}

/// Two links were sent to one person, who answered one. After the removal they answer the other, with
/// the very same key.
@Test func someoneRemovedDoesNotComeBackByALinkMadeBefore() async throws {
  let office = Office()
  let phone = iPhone(office, MemorySafe())
  let box = try await phone.openBox(deliverTo: nil)
  let links = [
    try await phone.invite(look: look, timeZone: nil),
    try await phone.invite(look: look, timeZone: nil),
  ]
  let feared = PhoneKeys()
  let answer = { (link: Invitation) in
    let hello = NoteContent.hello(
      .init(
        box: BoxAddress(number: somebody.number, publicKey: try feared.publicKey()),
        pass: newPass(), look: look, timeZone: nil, answering: link.answer))
    office.put(try Sealer(feared).seal(hello, to: box.publicKey, at: noon))
  }
  try answer(links[0])
  let first = try await phone.read(friends: [])
  #expect(first.count == 1)
  try await phone.done(Set(first.map(\.id)))
  let theirs = newPass()
  try await phone.allow(theirs)
  try await phone.refuse(links[0].pass)
  // Removed.
  try await phone.refuse(theirs)
  try answer(links[1])
  #expect(try await phone.read(friends: []).isEmpty)
}

// MARK: someone who wasn't

/// The box was erased after months away. The old iPhone makes it again from its old list, and the
/// current one, which has nothing new to say, never looks at what's there.
@Test func aFriendIsNotDroppedWhenAnOldIPhoneMakesTheBoxAgain() async throws {
  let office = Office()
  let keys = MemorySafe()
  let current = iPhone(office, keys)
  _ = try await current.openBox(deliverTo: Data([1]))
  let old = iPhone(office, copy(keys))
  _ = try await old.openBox(deliverTo: Data([2]))
  let friend = newPass()
  _ = try await current.openBox(deliverTo: Data([1]))
  try await current.allow(friend)
  office.erase()
  _ = try await old.read(friends: [])
  _ = try await current.openBox(deliverTo: Data([1]))
  _ = try await current.read(friends: [])
  #expect(office.passes == [Digest.of(friend.secret)])
}

/// A removal is an item of its own. An `allow` not yet sent is in the one item both iPhones write.
@Test func aFriendAddedOfflineIsNotLostWhenICloudBringsTheOthersList() async throws {
  let office = Office()
  let keys = MemorySafe()
  let one = iPhone(office, keys)
  _ = try await one.openBox(deliverTo: Data([1]))
  let others = copy(keys)
  let two = iPhone(office, others)
  let friend = newPass()
  office.goDown(true)
  await #expect(throws: PostError.offline) { try await one.allow(friend) }
  office.goDown(false)
  _ = try await two.openBox(deliverTo: Data([2]))
  _ = copy(others, into: keys)
  _ = try await one.openBox(deliverTo: Data([1]))
  _ = try await one.read(friends: [])
  #expect(office.passes == [Digest.of(friend.secret)])
}

/// Turning Friends off removes everyone, and is in that same item.
@Test func turningFriendsOffIsNotUndoneWhenICloudBringsTheOthersList() async throws {
  let office = Office()
  let keys = MemorySafe()
  let one = iPhone(office, keys)
  _ = try await one.openBox(deliverTo: Data([1]))
  try await one.allow(newPass())
  let others = copy(keys)
  let two = iPhone(office, others)
  office.goDown(true)
  await #expect(throws: PostError.offline) { try await one.closeBox() }
  office.goDown(false)
  _ = try await two.openBox(deliverTo: Data([2]))
  _ = copy(others, into: keys)
  _ = try? await one.read(friends: [])
  #expect(office.passes == nil)
}

/// iCloud took longer than the minute. The new iPhone's keys are saved under the old ones' name, and
/// the later of the two is what iCloud keeps on both.
@Test func keysThatArriveAfterTheWaitAreNotReplaced() async throws {
  let office = Office()
  let keys = MemorySafe()
  let old = iPhone(office, keys)
  let box = try await old.openBox(deliverTo: nil)
  try await old.allow(newPass())
  let fresh = MemorySafe()
  let new = iPhone(office, fresh)
  _ = try? await new.openBox(
    deliverTo: nil, after: ICloudWait(arrived: { false }, pause: { _ in }))
  _ = copy(fresh, into: keys)
  #expect(try await old.box() == box)
}

/// Each iPhone stayed within 40. Together they're over, the server refuses the whole call, and `read`
/// stops at that before it collects.
@Test func twoListsThatAreTooLongTogetherDoNotStopEveryonesNotes() async throws {
  let office = Office()
  let keys = MemorySafe()
  let one = iPhone(office, keys)
  _ = try await one.openBox(deliverTo: Data([1]))
  for _ in 0..<39 { try await one.allow(newPass()) }
  let two = iPhone(office, copy(keys))
  _ = try await two.openBox(deliverTo: Data([2]))
  office.goDown(true)
  try? await two.allow(newPass())
  office.goDown(false)
  _ = try await one.openBox(deliverTo: Data([1]))
  try await one.allow(newPass())
  await #expect(throws: Never.self) { _ = try await two.read(friends: []) }
}
