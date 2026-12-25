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

@Test func eachEndOfClosingIsSaidAndThePhonesMarkGoesWithTheLastOne() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let phone = HeldPhone(wire, Clock(server.now), server.calendar)
    #expect(await phone.post.goOnClosingBox() == .closed)
    _ = try await phone.open()
    wire.plug(false)
    await #expect(throws: PostError.offline) { try await phone.post.closeBox() }
    #expect(await phone.post.goOnClosingBox() == .waiting)
    #expect(phone.kept.read("post.device") != nil)
    wire.plug(true)
    #expect(await phone.post.goOnClosingBox() == .closed)
    #expect(phone.kept.read("post.device") == nil)
  }
}

@Test func closingOverAnotherIPhoneTakesAnAskOfItsOwn() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let clock = Clock(server.now)
    let (phone, other, box) = try await moved(server, wire, clock)
    await #expect(throws: PostError.movedAway) { try await phone.post.closeBox() }
    #expect(phone.kept.read("post.device") == nil)
    #expect(try await phone.post.friendsHere() == .elsewhere)
    #expect(phone.kept.read("post.device") == nil, "looking makes nothing")
    #expect(await phone.post.goOnClosingBox() == .elsewhere)

    // Asked to without internet, it isn't done over the other one's head later.
    wire.plug(false)
    await #expect(throws: PostError.offline) { try await phone.post.closeBox(takingOver: true) }
    wire.plug(true)
    #expect(await phone.post.goOnClosingBox() == .elsewhere)
    #expect(try await other.post.friendsHere() == .here)

    try await phone.post.closeBox(takingOver: true)
    #expect(phone.keys.read("post.keys." + box.number) == nil)
    #expect(phone.kept.read("post.device") == nil)
    await #expect(throws: PostError.self) { _ = try await other.post.collect() }
  }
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
    #expect(await phone.post.goOnClosingBox() == .noKeys)
    #expect(await !phone.post.finishClosingBox())
    for name in cloud.names(startingWith: "") { phone.keys.write(cloud.read(name), to: name) }
    wire.forget()
    #expect(await phone.post.goOnClosingBox() == .closed)
    #expect(wire.paths == ["/close"])
    #expect(phone.keys.read("post.keys." + box.number) == nil)
  }
}
