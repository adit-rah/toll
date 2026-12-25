import Foundation
import Promises
import Sealing
import Testing

@testable import PostOffice

// Closing asks the server, whatever this iPhone believes, and only its word removes what iCloud carries.

/// The synced items, which only the server's word may remove.
private func synced(_ safe: MemorySafe) -> [String] {
  safe.names(startingWith: "post.").filter { !$0.hasPrefix("post.closing.") }
}

/// An old iPhone that has seen Friends move, and one that hasn't heard yet.
@Test(arguments: [true, false])
func anIPhoneThatNoLongerHoldsTheBoxAsksAndTakesNothing(hasHeard: Bool) async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let clock = Clock(server.now)
    let phone = HeldPhone(wire, clock, server.calendar)
    _ = try await phone.open()
    let other = HeldPhone(server.wire, clock, server.calendar)
    carry(phone, to: other)
    _ = try await other.open()
    if hasHeard { _ = try await phone.post.read(friends: []) }
    let before = synced(phone.keys)
    wire.forget()
    await #expect(throws: PostError.movedAway) { try await phone.post.closeBox() }
    #expect(wire.paths == ["/close"])
    #expect(synced(phone.keys) == before)
    #expect(phone.keys.names(startingWith: "post.closing.").isEmpty)

    wire.plug(false)
    await #expect(throws: PostError.offline) { try await phone.post.closeBox() }
    wire.plug(true)
    #expect(await phone.post.finishClosingBox())
    #expect(synced(phone.keys) == before)
    #expect(phone.keys.names(startingWith: "post.closing.").isEmpty)
    #expect(try await other.post.friendsHere() == .here)
  }
}

@Test func askingAgainBeforeTheFirstGotThroughStillAsks() async throws {
  let wire = Unplugged(HolderRule())
  let (phone, _, _) = try await deletedOffline(
    Reached(wire: wire, calendar: toronto, now: noon), wire)
  phone.keys.write(nil, to: "post.box")
  await #expect(throws: PostError.offline) { try await phone.post.closeBox() }
  wire.plug(true)
  try await phone.post.closeBox()
  #expect(wire.paths == ["/close"])
  #expect(keyItems(phone.keys).isEmpty)
}

@Test(arguments: [
  (403, "<html>blocked</html>"), (404, "not found"), (429, ""), (500, ""), (401, ""),
])
func onlyTheServersWordRemovesTheKeys(status: Int, body: String) async throws {
  let server = Stub()
  let phone = Phone(server)
  _ = try await phone.post.openBox(deliverTo: nil)
  let before = synced(phone.keys)
  server.always(.status(status, body))
  await #expect(throws: PostError.self) { try await phone.post.closeBox() }
  #expect(await !phone.post.finishClosingBox())
  #expect(synced(phone.keys) == before)
}

/// Wherever it's stopped, keys are gone only for a box the server has closed, and marked off first.
@Test(arguments: [true, false], [true, false])
func stoppedAtEveryStepNothingSyncedGoesEarly(isHeldHere: Bool, losesDevice: Bool) async throws {
  for stopAt in 0..<40 {
    let power = Power()
    let server = HolderRule()
    let wire = Unplugged(server)
    let clock = Clock(noon)
    let (keys, local) = (FragileSafe(power: power), FragileSafe(power: power))
    func app() -> Post {
      Post(
        wire: Cuttable(inside: wire, power: power), keys: keys, kept: local, links: links,
        now: { clock.now }, calendar: { toronto }, pause: { _ in })
    }
    let box = try await app().openBox(deliverTo: nil, after: .startFresh)
    try await app().allow(heldPass())
    if !isHeldHere {
      let other = HeldPhone(server, clock)
      for name in keys.inside.names(startingWith: "") {
        other.keys.write(keys.inside.read(name), to: name)
      }
      _ = try await other.open()
    }
    func check() {
      let isClosed = server.boxes.box(box.number) == nil
      if keys.inside.read("post.keys." + box.number) == nil {
        #expect(isClosed, "\(stopAt)")
        #expect(keys.inside.read("post.off." + box.number) != nil, "\(stopAt)")
      }
      #expect(isHeldHere || !isClosed, "\(stopAt)")
    }

    power.cut(after: stopAt)
    try? await app().closeBox()
    power.restore()
    check()
    if losesDevice { local.inside.write(nil, to: "post.device") }
    power.cut(after: stopAt)
    _ = await app().finishClosingBox()
    power.restore()
    check()
    try? await app().closeBox()
    check()
    // With its own mark gone the server takes this phone for another, and it takes nothing.
    if isHeldHere, !losesDevice {
      #expect(server.boxes.box(box.number) == nil, "\(stopAt)")
      #expect(keyItems(keys.inside).isEmpty, "\(stopAt)")
    }
  }
}
