import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

/// The server's rules for passes, as post-office/src/calls.ts has them: versions, cancelled hashes
/// kept when a box is erased, and notes dropped without a word.
private final class Office: FakeServer {
  private struct State {
    var box: (version: Int, passes: [String])?
    var cancelled: Set<String> = []
  }
  private let state = Mutex(State())
  private let down = Mutex(false)
  var passes: [String] { state.withLock { $0.box?.passes ?? [] } }
  /// As the sweep does to a box nobody comes by.
  func erase() { state.withLock { $0.box = nil } }
  func goDown(_ now: Bool) { down.withLock { $0 = now } }

  struct Offline: Error {}
  private struct Said: Encodable {
    var version: Int
    var passes: [String]
    var cancelled: [String]?
  }
  private struct Asked: Decodable {
    var version: Int?
    var passes: [String]?
    var cancelled: [String]?
  }

  func answers(_ path: String, body: Data, signature: String?) async throws -> Answer {
    if down.withLock({ $0 }) { throw Offline() }
    let asked = try JSONDecoder().decode(Asked.self, from: body)
    let gone = Answer(status: 404, body: Data(#"{"error":"boxGone"}"#.utf8))
    return try state.withLock { state in
      if path == "/collect" {
        return state.box == nil ? gone : Answer(status: 200, body: Data(#"{"notes":[]}"#.utf8))
      }
      guard path == "/open", let version = asked.version, let passes = asked.passes else {
        return Answer(status: 204, body: Data())
      }
      state.cancelled.formUnion(asked.cancelled ?? [])
      state.box?.passes.removeAll { state.cancelled.contains($0) }
      if let box = state.box, box.version != version {
        let dead = passes.filter { state.cancelled.contains($0) }
        let said = Said(
          version: box.version, passes: box.passes, cancelled: dead.isEmpty ? nil : dead)
        return Answer(status: 409, body: try JSONEncoder().encode(said))
      }
      state.box = (version + 1, passes.filter { !state.cancelled.contains($0) })
      let dead = passes.filter { state.cancelled.contains($0) }
      if dead.isEmpty { return Answer(status: 204, body: Data()) }
      return Answer(status: 200, body: try JSONEncoder().encode(["cancelled": dead]))
    }
  }
}

private let feared = WritePass(secret: String(repeating: "x", count: 43))
private let hash = Digest.of(feared.secret)
private let look = WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue)

private func iPhone(_ office: Office, _ keys: any Safe) -> Post {
  Post(
    wire: office, keys: keys, kept: MemorySafe(), links: links, now: { noon },
    calendar: { toronto }, pause: { _ in })
}

private func copy(_ safe: MemorySafe, into other: MemorySafe = MemorySafe()) -> MemorySafe {
  for name in safe.names(startingWith: "") { other.write(safe.read(name), to: name) }
  return other
}

@Test func anOldIPhoneWithAnOldListRemakingAnErasedBoxBringsNobodyBack() async throws {
  let office = Office()
  let keys = MemorySafe()
  let current = iPhone(office, keys)
  _ = try await current.openBox(deliverTo: Data([1]))
  try await current.allow(feared)
  let old = iPhone(office, copy(keys))
  try await current.refuse(feared)
  office.erase()
  _ = try await old.openBox(deliverTo: Data([2]))
  _ = try await old.read(friends: [])
  #expect(office.passes == [])
  // And that phone now knows to take them off its list.
  #expect(try await old.isCancelled(feared))
}

@Test(arguments: [false, true])
func anAllowNeverSentIsNothingAfterARemoval(erased: Bool) async throws {
  let office = Office()
  let keys = MemorySafe()
  let current = iPhone(office, keys)
  _ = try await current.openBox(deliverTo: Data([1]))
  let behind = copy(keys)
  let old = iPhone(office, behind)
  _ = try await old.openBox(deliverTo: nil)
  office.goDown(true)
  await #expect(throws: PostError.offline) { try await old.allow(feared) }
  office.goDown(false)
  // The removal is made on a phone that never saw the allow arrive.
  try await current.openBox(deliverTo: nil, after: ICloudWait(arrived: { true }))
  try await current.refuse(feared)
  if erased { office.erase() }
  _ = try await old.openBox(deliverTo: Data([2]))
  _ = try await old.read(friends: [])
  #expect(office.passes == [])
  #expect(try await old.isCancelled(feared))
}

@Test func twoIPhonesListsBroughtTogetherKeepTheRemovalNotTheFriend() async throws {
  let office = Office()
  let keys = MemorySafe()
  let one = iPhone(office, keys)
  _ = try await one.openBox(deliverTo: nil)
  try await one.allow(feared)
  let other = copy(keys)
  let two = iPhone(office, other)
  // Removed on one while nothing can be told, and the other's older list is saved on top of it.
  office.goDown(true)
  await #expect(throws: PostError.offline) { try await one.refuse(feared) }
  office.goDown(false)
  _ = try await two.openBox(deliverTo: Data([2]))
  _ = copy(other, into: keys)
  _ = try await one.openBox(deliverTo: Data([1]))
  _ = try await one.read(friends: [])
  #expect(office.passes == [])
}

@Test func theSamePersonInvitedAgainGetsANewPassAndTheOldOneStaysDead() async throws {
  let office = Office()
  let phone = iPhone(office, MemorySafe())
  _ = try await phone.openBox(deliverTo: nil)
  try await phone.allow(feared)
  try await phone.refuse(feared)
  let invitation = try await phone.invite(look: look, timeZone: nil)
  try await phone.allow(feared)
  #expect(office.passes == [Digest.of(invitation.pass.secret)])
}

@Test func aNewIPhoneWaitsForICloudBeforeItMakesKeys() async throws {
  let looked = Mutex(0)
  let paused = Mutex(Duration.zero)
  _ = try await ICloudWait(
    arrived: {
      looked.withLock { $0 += 1 }
      return false
    }, pause: { time in paused.withLock { $0 += time } })
  #expect(paused.withLock { $0 } == .seconds(60))
  await #expect(throws: CancellationError.self) {
    _ = try await ICloudWait(arrived: { false }, pause: { _ in throw CancellationError() })
  }
}
