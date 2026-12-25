import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

// One iPhone acts for a person. These run against a stand-in that keeps the server's rule for who
// holds a box, and against the server's own code when `POST_OFFICE_URL` says where it is.

private let local = ProcessInfo.processInfo.environment["POST_OFFICE_URL"].flatMap(
  URL.init(string:))

/// `ManyBoxes`, with the holder in front of it, as post-office/src has it.
final class HolderRule: FakeServer {
  private struct State {
    var marks: [String: String] = [:]
    var cancelled: [String: Set<String>] = [:]
    var spent: [String: [String: Int]] = [:]
    var down = false
  }
  let boxes = ManyBoxes()
  private let state = Mutex(State())
  func goDown(_ now: Bool) { state.withLock { $0.down = now } }

  struct Offline: Error {}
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
    if state.withLock({ $0.down }) { throw Offline() }
    let asked = try JSONDecoder().decode(Asked.self, from: body)
    if path != "/leave" {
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
        let (gone, links) = state.withLock {
          ($0.cancelled[asked.box, default: []], $0.spent[asked.box, default: [:]])
        }
        let all = Everything(
          passes: box.passes.filter { !gone.contains($0) && links[$0] == nil },
          version: box.version,
          cancelled: Array(gone), spent: links)
        return Answer(status: 200, body: try JSONEncoder().encode(all))
      }
    }
    let answer = try await boxes.post(path, body: body, signature: signature)
    // As the server does: a closed box has no holder.
    if path == "/close", answer.status == 200 {
      state.withLock { $0.marks[asked.box] = nil }
    }
    return answer
  }
}

func heldPass() -> WritePass { WritePass(secret: randomBytes(32).urlSafe) }
let heldLook = WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue)

struct HeldPhone {
  let keys = MemorySafe()
  let kept = MemorySafe()
  let clock: Clock
  let post: Post

  init(_ wire: any Wire, _ clock: Clock, _ calendar: Calendar = toronto) {
    self.clock = clock
    post = Post(
      wire: wire, keys: keys, kept: kept, links: links, now: { clock.now }, calendar: { calendar },
      pause: { _ in })
  }

  func open(_ waited: ICloudWait = .startFresh) async throws -> BoxAddress {
    try await post.openBox(deliverTo: nil, after: waited)
  }
}

/// What iCloud brings, all of it or the items whose names start so.
func carry(_ from: HeldPhone, to other: HeldPhone, only prefix: String = "") {
  for name in from.keys.names(startingWith: prefix) {
    other.keys.write(from.keys.read(name), to: name)
  }
}

func writeAsFriend(
  _ name: PhoneKeys, writes box: BoxAddress, _ pass: WritePass, on server: Reached, at now: Date
) async throws {
  let post = HeldPhone(server.wire, Clock(now), server.calendar).post
  for note in try Sealer(name).seal(.takeDown, to: box.publicKey, at: now) {
    try await post.leave(note, in: box, pass: pass)
  }
}

struct Reached {
  let wire: any Wire
  let calendar: Calendar
  let now: Date
}

let patient: TimeInterval = 600

/// The stand-in at noon in Toronto, and the real server's code if it's running, by the real time and
/// with a clock that reads noon.
func reached() throws -> [Reached] {
  var all = [Reached(wire: HolderRule(), calendar: toronto, now: noon)]
  if let local {
    let now = Date()
    var day = Calendar(identifier: .gregorian)
    day.timeZone = try #require(
      TimeZone(secondsFromGMT: (12 - Int(now.timeIntervalSince1970 / 3600) % 24) * 3600))
    // The server on this machine always answers, but a full machine can be slow to: these tests wait
    // for the answer, not for the clock.
    let wire = URLSessionWire(base: local, patience: patient)
    all.append(Reached(wire: wire, calendar: day, now: now))
  }
  return all
}

@Test func theOldIPhoneSaysItHasMovedAndDoesNothing() async throws {
  for server in try reached() {
    let clock = Clock(server.now)
    let (old, new) = (
      HeldPhone(server.wire, clock, server.calendar), HeldPhone(server.wire, clock, server.calendar)
    )
    let box = try await old.open()
    let pass = heldPass()
    try await old.post.allow(pass)
    carry(old, to: new)
    #expect(try await new.post.friendsHere() == .elsewhere)
    _ = try await new.open()
    #expect(try await new.post.friendsHere() == .here)

    // It hasn't heard from iCloud, so it finds out from the server.
    #expect(try await old.post.read(friends: []).isEmpty)
    #expect(try await old.post.friendsHere() == .elsewhere)
    let items = old.keys.names(startingWith: "")
    await #expect(throws: PostError.movedAway) { try await old.post.allow(heldPass()) }
    await #expect(throws: PostError.movedAway) { try await old.post.refuse(pass) }
    await #expect(throws: PostError.movedAway) { try await old.post.closeBox() }
    await #expect(throws: PostError.movedAway) {
      _ = try await old.post.invite(look: heldLook, timeZone: nil)
    }
    let sent = try await old.post.send(
      .takeDown, to: box, pass: pass, notAfter: clock.now + 3600)
    #expect(sent == .not)
    try await old.post.deliverAlerts(to: Data(repeating: 1, count: 32))
    #expect(old.keys.names(startingWith: "") == items)

    // And it moves back only when the person says so.
    _ = try await old.open()
    #expect(try await old.post.friendsHere() == .here)
    #expect(try await new.post.read(friends: []).isEmpty)
    #expect(try await new.post.friendsHere() == .elsewhere)
    try await old.post.closeBox()
  }
}

@Test func theServersWordOnWhoIsGoneBeatsAnOldCopy() async throws {
  for server in try reached() {
    let clock = Clock(server.now)
    let (old, new) = (
      HeldPhone(server.wire, clock, server.calendar), HeldPhone(server.wire, clock, server.calendar)
    )
    let box = try await old.open()
    let (feared, later) = (heldPass(), heldPass())
    try await old.post.allow(feared)
    carry(old, to: new)
    // After the copy: one removed, one added.
    try await old.post.refuse(feared)
    try await old.post.allow(later)
    _ = try await new.open()
    #expect(try await new.post.isCancelled(feared))
    let sam = PhoneKeys()
    let friends: Set<Data> = [try sam.publicKey()]
    try await writeAsFriend(sam, writes: box, feared, on: server, at: clock.now)
    #expect(try await new.post.read(friends: friends).isEmpty)
    // Unknown to the copy, and kept.
    try await writeAsFriend(sam, writes: box, later, on: server, at: clock.now)
    #expect(try await new.post.read(friends: friends).count == 1)
    try await new.post.closeBox()
  }
}

@Test func aMoveThatDidNotReachTheServerLeavesItWhereItWas() async throws {
  let server = HolderRule()
  let clock = Clock()
  let (old, new) = (HeldPhone(server, clock), HeldPhone(server, clock))
  _ = try await old.open()
  carry(old, to: new)
  server.goDown(true)
  await #expect(throws: PostError.offline) { _ = try await new.open() }
  server.goDown(false)
  #expect(try await new.post.friendsHere() == .elsewhere)
}

@Test func anIPhoneOffForAMonthCarriesOn() async throws {
  let server = HolderRule()
  let clock = Clock()
  let phone = HeldPhone(server, clock)
  let box = try await phone.open()
  let pass = heldPass()
  try await phone.post.allow(pass)
  let link = try await phone.post.invite(look: heldLook, timeZone: nil)
  clock.now = noon + 31 * 86400
  let sam = PhoneKeys()
  try await writeAsFriend(
    sam, writes: box, pass, on: Reached(wire: server, calendar: toronto, now: clock.now),
    at: clock.now)
  #expect(try await phone.post.read(friends: [try sam.publicKey()]).count == 1)
  // The link ended while it was off.
  #expect(server.boxes.box(box.number)?.passes == [Digest.of(pass.secret)])
  #expect(!(server.boxes.box(box.number)?.passes.contains(Digest.of(link.pass.secret)) ?? true))
}

@Test func aLostKeychainIsSaidToBeLookingAndStartsFreshOnlyWhenAsked() async throws {
  for server in try reached() {
    let clock = Clock(server.now)
    let (old, new) = (
      HeldPhone(server.wire, clock, server.calendar), HeldPhone(server.wire, clock, server.calendar)
    )
    let first = try await old.open()
    let nothing = try await ICloudWait(arrived: { false }, pause: { _ in })
    await #expect(throws: PostError.looking) { _ = try await new.open(nothing) }
    #expect(new.keys.names(startingWith: "").isEmpty)
    clock.now += 60
    let second = try await new.open()
    #expect(second != first)
    // The old keys turn up after all: the older box is closed, from the new iPhone.
    carry(old, to: new, only: "post.keys.")
    _ = try await new.post.read(friends: [])
    #expect(try new.keys.load(Bool.self, "post.off.\(first.number)") == true)
    #expect(try await new.post.box() == second)
    carry(new, to: old)
    #expect(try await old.post.read(friends: []).isEmpty)
    #expect(try await old.post.friendsHere() == .elsewhere)
    try await new.post.closeBox()
  }
}

@Test func anOldIPhoneOpenedAgainLaterSendsNothing() async throws {
  let server = HolderRule()
  let clock = Clock()
  let (old, new) = (HeldPhone(server, clock), HeldPhone(server, clock))
  let box = try await old.open()
  carry(old, to: new)
  _ = try await new.open()
  clock.now = noon + 3600
  let asked = server.boxes.asked.count
  // Its copy still says it holds the box.
  let sent = try await old.post.send(.takeDown, to: box, pass: heldPass(), notAfter: noon + 86400)
  #expect(sent == .not)
  #expect(server.boxes.asked.count == asked)
  #expect(try await old.post.friendsHere() == .elsewhere)
}

@Test func offArrivingAloneClosesTheBox() async throws {
  let server = HolderRule()
  let phone = HeldPhone(server, Clock())
  let box = try await phone.open()
  try phone.keys.save(true, "post.off.\(box.number)")
  #expect(try await phone.post.read(friends: []).isEmpty)
  #expect(server.boxes.box(box.number) == nil)
  #expect(try await phone.post.friendsHere() == .notFound)
}

/// A tap that moves it here says why it couldn't: the hour, or that the server wasn't reached.
@Test func aMoveTappedAtNightSaysItIsTheHour() async throws {
  let server = HolderRule()
  let clock = Clock()
  let (old, new) = (HeldPhone(server, clock), HeldPhone(server, clock))
  _ = try await old.open()
  carry(old, to: new)
  clock.now = moment(1, 16, 3)
  await #expect(throws: PostError.notNow) { _ = try await new.open() }
  #expect(try await new.post.friendsHere() == .elsewhere)
  clock.now = moment(1, 16, 5)
  server.goDown(true)
  await #expect(throws: PostError.offline) { _ = try await new.open() }
}
