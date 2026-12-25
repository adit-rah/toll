import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

// What deleting everything is told, and what closing a box over another iPhone takes.

/// Friends on `phone`, then moved to `other`.
private func moved(_ server: Reached, _ wire: Unplugged, _ clock: Clock) async throws -> (
  HeldPhone, HeldPhone, BoxAddress
) {
  let phone = HeldPhone(wire, clock, server.calendar)
  let box = try await phone.open()
  let other = HeldPhone(server.wire, clock, server.calendar)
  carry(phone, to: other)
  _ = try await other.open()
  return (phone, other, box)
}

@Test func eachBoxGetsItsOwnAnswerAndTheMarkStaysWhileOneWaits() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let phone = HeldPhone(wire, Clock(server.now), server.calendar)
    #expect(await phone.post.deleteBoxes() == [:])
    let box = try await phone.open()
    wire.plug(false)
    #expect(await phone.post.deleteBoxes() == [box.number: .waiting])
    #expect(phone.kept.read("post.device") != nil, "the wish takes it")
    let device = try #require(phone.kept.read("post.device"))
    #expect(!String(decoding: device, as: UTF8.self).contains("alert"), "no address stays")
    wire.plug(true)
    #expect(await phone.post.goOnClosing() == [box.number: .closed])
    #expect(phone.kept.read("post.device") == nil)
    #expect(await phone.post.goOnClosing() == [:])
    #expect(await phone.post.deleteBoxes() == [:])
  }
}

@Test func aBoxHeldElsewhereStaysToBeClosedAndLookingMakesNothing() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let (phone, other, box) = try await moved(server, wire, Clock(server.now))
    #expect(await phone.post.deleteBoxes() == [box.number: .elsewhere])
    #expect(await phone.post.goOnClosing() == [box.number: .elsewhere])
    wire.plug(false)
    #expect(await phone.post.goOnClosing() == [box.number: .elsewhere])
    wire.plug(true)
    await #expect(throws: PostError.movedAway) { try await phone.post.closeBox() }
    #expect(try await phone.post.friendsHere() == .elsewhere)
    #expect(try await other.post.friendsHere() == .here)
    // The one that holds it closes it: the first then hears it's closed.
    try await other.post.closeBox()
    #expect(await phone.post.goOnClosing() == [box.number: .closed])
    #expect(phone.kept.read("post.device") == nil)
    #expect(try await phone.post.friendsHere() == .notFound)
    #expect(phone.kept.read("post.device") == nil, "looking makes nothing")
  }
}

@Test func withoutTheKeysNothingIsKnownWhateverWasHeard() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let (phone, _, box) = try await moved(server, wire, Clock(server.now))
    _ = try await phone.post.read(friends: [])
    for name in phone.keys.names(startingWith: "") { phone.keys.write(nil, to: name) }
    #expect(await phone.post.deleteBoxes() == [box.number: .noKeys])
    #expect(await phone.post.goOnClosing() == [box.number: .noKeys])
    await #expect(throws: PostError.movedAway) { try await phone.post.closeBox() }
  }
}

@Test func aFriendWithoutTheKeysIsNotDone() async throws {
  let server = HolderRule()
  let old = HeldPhone(server, Clock(noon))
  let box = try await old.open()
  try await old.post.allow(heldPass())
  let phone = HeldPhone(server, Clock(noon))
  carry(old, to: phone, only: "post.friend.")
  #expect(await !phone.post.finishClosingBox())
  #expect(await phone.post.deleteBoxes() == [box.number: .noKeys])
  for name in phone.keys.names(startingWith: "post.friend.") { phone.keys.write(nil, to: name) }
  #expect(await phone.post.goOnClosing() == [box.number: .noKeys], "the wish is kept")
}

@Test func withoutItsKeysABoxIsNotCalledClosedAndIsWhenTheyCome() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let phone = HeldPhone(wire, Clock(server.now), server.calendar)
    let box = try await phone.open()
    let cloud = MemorySafe()
    for name in phone.keys.names(startingWith: "") {
      cloud.write(phone.keys.read(name), to: name)
      phone.keys.write(nil, to: name)
    }
    await #expect(throws: PostError.looking) { try await phone.post.closeBox() }
    #expect(await phone.post.goOnClosing() == [box.number: .noKeys])
    for name in cloud.names(startingWith: "") { phone.keys.write(cloud.read(name), to: name) }
    wire.forget()
    #expect(await phone.post.goOnClosing() == [box.number: .closed])
    #expect(wire.paths == ["/close"])
    #expect(phone.keys.read("post.keys." + box.number) == nil)
  }
}

/// Another box set up and moved here after deleting without internet: the old one still closes.
@Test func aBoxDeletedWithoutInternetIsClosedBeforeAnotherIsSetUpHere() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let clock = Clock(server.now)
    let phone = HeldPhone(wire, clock, server.calendar)
    let old = try await phone.open()
    wire.plug(false)
    #expect(await phone.post.deleteBoxes() == [old.number: .waiting])
    clock.now = server.now + 60
    let other = HeldPhone(server.wire, clock, server.calendar)
    let box = try await other.open()
    carry(other, to: phone)
    wire.plug(true)
    wire.forget()
    #expect(try await phone.open() == box)
    #expect(wire.paths.first == "/close")
    #expect(phone.keys.read("post.keys." + old.number) == nil)
    #expect(await phone.post.goOnClosing() == [:])
  }
}

/// Stopped anywhere while closing, friends, links and removals and all, it's finished at a later launch.
@Test func stoppedAtEveryStepNothingOfAClosedBoxStays() async throws {
  for stopAt in 0..<60 {
    let power = Power()
    let server = HolderRule()
    let (keys, local) = (FragileSafe(power: power), FragileSafe(power: power))
    func app() -> Post {
      Post(
        wire: server, keys: keys, kept: local, links: links, now: { noon },
        calendar: { toronto }, pause: { _ in })
    }
    let box = try await app().openBox(deliverTo: nil, after: .startFresh)
    let gone = heldPass()
    try await app().allow(heldPass())
    try await app().allow(gone)
    try await app().refuse(gone)
    _ = try await app().invite(look: heldLook, timeZone: nil)

    power.cut(after: stopAt)
    _ = await app().deleteBoxes()
    power.restore()
    // Stopped before the wish was written, the person's deleting is still to be done: asked again.
    if try #require(await app().goOnClosing()).isEmpty { _ = await app().deleteBoxes() }
    _ = await app().goOnClosing()
    let left = keys.inside.names(startingWith: "post.")
    #expect(left == ["post.off." + box.number], "\(stopAt)")
    #expect(local.inside.read("post.device") == nil, "\(stopAt)")
    #expect(server.boxes.box(box.number) == nil, "\(stopAt)")
  }
}

private struct Refusing: Safe {
  struct Refused: Error {}
  let inside: MemorySafe
  func read(_ name: String) throws -> Data? { inside.read(name) }
  func names(startingWith prefix: String) throws -> [String] {
    inside.names(startingWith: prefix)
  }
  func write(_ data: Data?, to name: String) throws { throw Refused() }
}

@Test func whatCannotBeWrittenDownGetsNoAnswerAndNothingIsMoved() async throws {
  let server = HolderRule()
  let phone = HeldPhone(server, Clock(noon))
  let box = try await phone.open()
  let other = HeldPhone(server, Clock(noon))
  carry(phone, to: other)
  _ = try await other.open()
  let post = Post(
    wire: server, keys: phone.keys, kept: Refusing(inside: phone.kept), links: links,
    now: { noon }, calendar: { toronto }, pause: { _ in })
  #expect(await post.deleteBoxes() == nil)
  await #expect(throws: PostError.notSaved) {
    _ = try await post.openBox(deliverTo: nil, after: .startFresh)
  }
  #expect(try await other.post.friendsHere() == .here)
  #expect(server.boxes.box(box.number) != nil)
}

/// The server does what's asked by a move, and its answer can be lost.
private final class Deaf: Wire {
  private let inside: any Wire
  private let deaf = Mutex(false)
  init(_ inside: any Wire) { self.inside = inside }
  func stopHearing(_ now: Bool) { deaf.withLock { $0 = now } }
  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    let answer = try await inside.post(path, body: body, signature: signature)
    if path == "/open", deaf.withLock({ $0 }) { throw URLError(.timedOut) }
    return answer
  }
}

/// Told it's on another iPhone, then chosen to be used here: that ends its closing, heard of or not.
@Test(arguments: [true, false])
func aBoxTakenBackIsNotClosedLater(isHeard: Bool) async throws {
  for server in try reached() {
    let wire = Deaf(server.wire)
    let clock = Clock(server.now)
    let phone = HeldPhone(wire, clock, server.calendar)
    let box = try await phone.open()
    let other = HeldPhone(server.wire, clock, server.calendar)
    carry(phone, to: other)
    _ = try await other.open()
    #expect(await phone.post.deleteBoxes() == [box.number: .elsewhere])
    carry(other, to: phone)
    let older = phone.keys.read("post.box")

    wire.stopHearing(!isHeard)
    _ = try? await phone.open()
    let expected: FriendsHere = isHeard ? .here : .elsewhere
    #expect(try await phone.post.friendsHere() == expected, "not before the server says so")
    // iCloud brings the other one's word on who holds it, after.
    phone.keys.write(older, to: "post.box")
    wire.stopHearing(false)
    #expect(await phone.post.goOnClosing() == [:])
    #expect(phone.kept.read("post.device") != nil)
    // Asking again ends in the same place.
    #expect(try await phone.open() == box)
    #expect(try await phone.post.friendsHere() == .here)

    // Deleting again is a new asking, and closes it.
    #expect(await phone.post.deleteBoxes() == [box.number: .closed])
  }
}

/// A move back here, stopped at each of its writes, then the next launch going on with the deletion.
@Test func aMoveBackHereStoppedAtAnyWriteClosesNothing() async throws {
  var wasStopped = true
  for stopAt in 0..<60 where wasStopped {
    let power = Power()
    let server = HolderRule()
    let (keys, local) = (FragileSafe(power: power), FragileSafe(power: power))
    func app() -> Post {
      Post(
        wire: server, keys: keys, kept: local, links: links, now: { noon },
        calendar: { toronto }, pause: { _ in })
    }
    let box = try await app().openBox(deliverTo: nil, after: .startFresh)
    let other = HeldPhone(server, Clock(noon))
    for name in keys.inside.names(startingWith: "") {
      other.keys.write(keys.inside.read(name), to: name)
    }
    _ = try await other.open()
    #expect(await app().deleteBoxes() == [box.number: .elsewhere])
    for name in other.keys.names(startingWith: "") {
      keys.inside.write(other.keys.read(name), to: name)
    }

    power.cut(after: stopAt)
    let opened = try? await app().openBox(deliverTo: nil, after: .startFresh)
    wasStopped = opened == nil
    power.restore()
    _ = await app().goOnClosing()
    #expect(server.boxes.box(box.number) != nil, "\(stopAt)")
    // Asked again, it ends here with nothing left to close.
    #expect(try await app().openBox(deliverTo: nil, after: .startFresh) == box, "\(stopAt)")
    #expect(try await app().friendsHere() == .here, "\(stopAt)")
    #expect(await app().goOnClosing() == [:], "\(stopAt)")
  }
  #expect(!wasStopped, "every write was reached")
}

/// Last used an older box here, with a newer one on the other iPhone: it's still seen there.
@Test func aNewerBoxElsewhereIsStillSeenThereAfterDeleting() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let clock = Clock(server.now)
    let phone = HeldPhone(wire, clock, server.calendar)
    let old = try await phone.open()
    clock.now = server.now + 60
    let other = HeldPhone(server.wire, clock, server.calendar)
    let box = try await other.open()
    carry(other, to: phone)
    let answers = await phone.post.deleteBoxes()
    #expect(answers == [old.number: .closed, box.number: .elsewhere])
    #expect(try await phone.post.friendsHere() == .elsewhere)
    #expect(try await phone.post.box() == box)
    #expect(try await other.post.friendsHere() == .here)
  }
}

/// A's move reaches the server and its app never hears. B, which believes it still has the box, is
/// tapped: it's B's only once the server says so, and deleting on A leaves it.
@Test func aTapOnTheOtherIPhoneAsksSoThatDeletingLeavesItsBox() async throws {
  for server in try reached() {
    let lost = Deaf(server.wire)
    let wire = Unplugged(server.wire)
    let clock = Clock(server.now)
    let second = HeldPhone(wire, clock, server.calendar)
    let box = try await second.open()
    let first = HeldPhone(lost, clock, server.calendar)
    carry(second, to: first)
    lost.stopHearing(true)
    await #expect(throws: PostError.offline) { _ = try await first.open() }
    lost.stopHearing(false)

    wire.plug(false)
    await #expect(throws: PostError.offline) { _ = try await second.open() }
    wire.plug(true)
    wire.forget()
    #expect(try await second.open() == box)
    #expect(wire.paths.first == "/open")
    #expect(try await second.post.friendsHere() == .here)
    #expect(await first.post.deleteBoxes() == [box.number: .elsewhere])
    #expect(try await second.post.friendsHere() == .here)
  }
}

/// Friends on the iPhone that has it goes on without the server until someone taps.
@Test func withoutATapNothingNewIsAsked() async throws {
  let wire = Unplugged(HolderRule())
  let phone = HeldPhone(wire, Clock(noon))
  _ = try await phone.open()
  wire.forget()
  try await phone.post.deliverAlerts(to: Data([1]))
  #expect(wire.paths == ["/open"], "only the new address")
  wire.forget()
  try await phone.post.deliverAlerts(to: Data([1]))
  #expect(wire.paths.isEmpty)
  wire.plug(false)
  #expect(try await phone.post.friendsHere() == .here)
}
