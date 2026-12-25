import Foundation
import Promises
import Sealing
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

@Test func eachBoxSeenGetsItsOwnAnswerAndTheMarkStaysWhileOneWaits() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let phone = HeldPhone(wire, Clock(server.now), server.calendar)
    #expect(try await phone.post.boxesSeen().isEmpty)
    let box = try await phone.open()
    let seen = try await phone.post.boxesSeen()
    #expect(seen == [box.number])
    wire.plug(false)
    #expect(await phone.post.close(seen) == [box.number: .waiting])
    #expect(await !phone.post.letGo())
    #expect(phone.kept.read("post.device") != nil, "closing takes it")
    wire.plug(true)
    #expect(await phone.post.goOnClosing(seen) == [box.number: .closed])
    #expect(try await phone.post.boxesSeen().isEmpty)
    #expect(await phone.post.letGo())
    #expect(phone.kept.read("post.device") == nil)
    #expect(await phone.post.goOnClosing(seen) == [box.number: .closed])
  }
}

@Test func aBoxHeldElsewhereIsSaidAndLookingMakesNothing() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let (phone, other, box) = try await moved(server, wire, Clock(server.now))
    #expect(await phone.post.close([box.number]) == [box.number: .elsewhere])
    #expect(await phone.post.goOnClosing([box.number]) == [box.number: .elsewhere])
    await #expect(throws: PostError.movedAway) { try await phone.post.closeBox() }
    #expect(await phone.post.letGo())
    #expect(phone.kept.read("post.device") == nil)
    #expect(try await phone.post.friendsHere() == .elsewhere)
    #expect(phone.kept.read("post.device") == nil, "looking makes nothing")
    #expect(try await other.post.friendsHere() == .here)
    #expect(await other.post.letGo())
    #expect(other.kept.read("post.device") != nil, "the box in use is here")
  }
}

/// Said to be elsewhere, let go, and then iCloud takes the keys: nothing is written down again.
@Test func askingAboutABoxWithNoKeysLeavesNothingBehind() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let (phone, _, box) = try await moved(server, wire, Clock(server.now))
    #expect(await phone.post.close([box.number]) == [box.number: .elsewhere])
    #expect(await phone.post.letGo())
    for name in phone.keys.names(startingWith: "") { phone.keys.write(nil, to: name) }
    #expect(await phone.post.goOnClosing([box.number]) == [box.number: .noKeys])
    #expect(phone.keys.names(startingWith: "").isEmpty)
    #expect(phone.kept.read("post.device") == nil)
  }
}

@Test func knownToBeElsewhereIsSaidWithoutTheKeys() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let (phone, _, box) = try await moved(server, wire, Clock(server.now))
    _ = try await phone.post.read(friends: [])
    for name in phone.keys.names(startingWith: "") { phone.keys.write(nil, to: name) }
    #expect(try await phone.post.boxesSeen() == [box.number])
    #expect(await phone.post.close([box.number]) == [box.number: .elsewhere])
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
  #expect(try await phone.post.boxesSeen() == [box.number])
  #expect(await !phone.post.finishClosingBox())
  #expect(await phone.post.close([box.number]) == [box.number: .noKeys])
  for name in phone.keys.names(startingWith: "post.friend.") { phone.keys.write(nil, to: name) }
  #expect(try await phone.post.boxesSeen() == [box.number], "its closing is written down")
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
    #expect(await phone.post.goOnClosing([box.number]) == [box.number: .noKeys])
    for name in cloud.names(startingWith: "") { phone.keys.write(cloud.read(name), to: name) }
    wire.forget()
    #expect(await phone.post.goOnClosing([box.number]) == [box.number: .closed])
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
    #expect(await phone.post.close([old.number]) == [old.number: .waiting])
    clock.now = server.now + 60
    let other = HeldPhone(server.wire, clock, server.calendar)
    let box = try await other.open()
    carry(other, to: phone)
    wire.plug(true)
    wire.forget()
    #expect(try await phone.open() == box)
    #expect(wire.paths.first == "/close")
    #expect(phone.keys.read("post.keys." + old.number) == nil)
    #expect(await phone.post.goOnClosing([old.number, box.number]) == [old.number: .closed])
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
    _ = await app().close([box.number])
    power.restore()
    // No answer was written down, so the next launch deletes again, with whatever is still seen.
    let seen = try await app().boxesSeen().union([box.number])
    #expect(await app().close(seen) == [box.number: .closed], "\(stopAt)")
    let left = keys.inside.names(startingWith: "post.")
    #expect(left == ["post.off." + box.number], "\(stopAt)")
    #expect(try await app().boxesSeen().isEmpty, "\(stopAt)")
    #expect(await app().letGo(), "\(stopAt)")
    #expect(local.inside.read("post.device") == nil, "\(stopAt)")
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

@Test func whatCannotBeWrittenDownGetsNoAnswer() async throws {
  let server = HolderRule()
  let phone = HeldPhone(server, Clock(noon))
  let box = try await phone.open()
  let post = Post(
    wire: server, keys: Refusing(inside: phone.keys), kept: Refusing(inside: phone.kept),
    links: links, now: { noon }, calendar: { toronto }, pause: { _ in })
  #expect(await post.close([box.number]).isEmpty)
  #expect(server.boxes.box(box.number) != nil)
}
