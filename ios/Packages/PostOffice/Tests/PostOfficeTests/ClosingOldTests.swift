import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

// "Delete everything" without internet keeps what closing the box takes, and nothing else. Closing it
// later, days or months on, must reach that box only.

private let stays = ["post.box", "post.keys.", "post.off.", "post.closing.", "post.device"]

/// What deleting everything leaves in the Keychain while the box waits.
private func eraseAllButClosing(_ safes: [any Safe]) throws {
  for safe in safes {
    for name in try safe.names(startingWith: "") where !stays.contains(where: name.hasPrefix) {
      try safe.write(nil, to: name)
    }
  }
}

private func keyItems(_ safe: MemorySafe) -> [String] {
  safe.names(startingWith: "post.keys.")
}

/// A server this phone may not reach, and what reached it.
private final class Unplugged: Wire {
  private let inside: any Wire
  private let state = Mutex((on: true, paths: [String]()))
  init(_ inside: any Wire) { self.inside = inside }
  func plug(_ on: Bool) { state.withLock { $0.on = on } }
  func forget() { state.withLock { $0.paths = [] } }
  var paths: [String] { state.withLock { $0.paths } }

  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    let on = state.withLock { state in
      if state.on { state.paths.append(path) }
      return state.on
    }
    guard on else { throw URLError(.notConnectedToInternet) }
    return try await inside.post(path, body: body, signature: signature)
  }
}

/// A box with a friend, deleted without internet.
private func deletedOffline(_ server: Reached, _ wire: Unplugged) async throws -> (
  HeldPhone, Clock, BoxAddress
) {
  let clock = Clock(server.now)
  let phone = HeldPhone(wire, clock, server.calendar)
  let box = try await phone.open()
  try await phone.post.allow(heldPass())
  wire.plug(false)
  await #expect(throws: PostError.offline) { try await phone.post.closeBox() }
  try eraseAllButClosing([phone.keys, phone.kept])
  wire.forget()
  return (phone, clock, box)
}

@Test func aBoxSetUpTheSameDayKeepsItsNotesWhenTheOldOneIsClosed() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let (phone, clock, old) = try await deletedOffline(server, wire)

    // Another of their phones starts fresh, a friend writes to it, and iCloud brings it here.
    clock.now = server.now + 60
    let other = HeldPhone(server.wire, clock, server.calendar)
    let box = try await other.open()
    let sam = PhoneKeys()
    let pass = heldPass()
    try await other.post.allow(pass)
    try await writeAsFriend(sam, writes: box, pass, on: server, at: clock.now)
    carry(other, to: phone)
    #expect(try await phone.post.box() == box)

    wire.plug(true)
    #expect(await phone.post.finishClosingBox())
    #expect(await phone.post.finishClosingBox())
    #expect(wire.paths == ["/close"])
    #expect(keyItems(phone.keys) == ["post.keys." + box.number])
    #expect(try await phone.post.box() == box)
    #expect(try await !other.post.collect().isEmpty, "the new box's notes are still there")
    #expect(old != box)
  }
}

@Test func closingTheOldBoxLeavesNothingOfIt() async throws {
  let wire = Unplugged(HolderRule())
  let (phone, _, _) = try await deletedOffline(
    Reached(wire: wire, calendar: toronto, now: noon), wire)
  wire.plug(true)
  #expect(await phone.post.finishClosingBox())
  #expect(wire.paths == ["/close"])
  #expect(keyItems(phone.keys).isEmpty)
  #expect(phone.keys.read("post.box") == nil)
  #expect(phone.keys.names(startingWith: "post.closing.").isEmpty)
  #expect(await phone.post.finishClosingBox())
  #expect(wire.paths == ["/close"])
}

@Test func aPhoneWithNothingKeptWritesNothing() async throws {
  let phone = HeldPhone(HolderRule(), Clock(noon))
  #expect(await phone.post.finishClosingBox())
  #expect(await phone.post.forgetClosingBox())
  #expect(phone.keys.names(startingWith: "").isEmpty)
  #expect(phone.kept.names(startingWith: "").isEmpty)
}

@Test func aServerDownForAWeekOnlyMakesItWait() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let (phone, clock, _) = try await deletedOffline(server, wire)
    let waiting = keyItems(phone.keys)
    #expect(!waiting.isEmpty)
    for day in 0..<7 {
      clock.now = server.now + Double(day) * 86_400
      #expect(await !phone.post.finishClosingBox())
      #expect(keyItems(phone.keys) == waiting)
    }
    // The real server goes by the real time.
    clock.now = server.now
    wire.plug(true)
    #expect(await phone.post.finishClosingBox())
    #expect(keyItems(phone.keys).isEmpty)
  }
}

@Test(arguments: [true, false])
func afterNinetyEightDaysItIsClosedOrForgotten(isOnline: Bool) async throws {
  let wire = Unplugged(HolderRule())
  let (phone, clock, _) = try await deletedOffline(
    Reached(wire: wire, calendar: toronto, now: noon), wire)
  clock.now = noon + 99 * 86_400
  if isOnline {
    wire.plug(true)
    #expect(await phone.post.finishClosingBox())
  } else {
    #expect(await !phone.post.finishClosingBox())
    #expect(await phone.post.forgetClosingBox())
  }
  #expect(wire.paths == (isOnline ? ["/close"] : []))
  #expect(keyItems(phone.keys).isEmpty)
  #expect(phone.keys.read("post.box") == nil)
  #expect(phone.keys.names(startingWith: "post.closing.").isEmpty)
}

@Test func forgettingTheOldBoxLeavesANewOne() async throws {
  let server = HolderRule()
  let wire = Unplugged(server)
  let (phone, clock, _) = try await deletedOffline(
    Reached(wire: server, calendar: toronto, now: noon), wire)
  clock.now = noon + 99 * 86_400
  let other = HeldPhone(server, clock)
  let box = try await other.open()
  try await other.post.allow(heldPass())
  carry(other, to: phone)
  let friends = phone.keys.names(startingWith: "post.friend.")
  #expect(await phone.post.forgetClosingBox())
  #expect(keyItems(phone.keys) == ["post.keys." + box.number])
  #expect(phone.keys.names(startingWith: "post.friend.") == friends)
  #expect(try await phone.post.box() == box)
}

@Test func aBoxAnotherPhoneHasTakenIsLeftToIt() async throws {
  for server in try reached() {
    let wire = Unplugged(server.wire)
    let clock = Clock(server.now)
    let phone = HeldPhone(wire, clock, server.calendar)
    let box = try await phone.open()
    let other = HeldPhone(server.wire, clock, server.calendar)
    carry(phone, to: other)
    wire.plug(false)
    await #expect(throws: PostError.offline) { try await phone.post.closeBox() }
    _ = try await other.open()
    wire.plug(true)
    #expect(await phone.post.finishClosingBox())
    #expect(keyItems(phone.keys) == ["post.keys." + box.number])
    #expect(try await other.post.friendsHere() == .here)
  }
}

/// The server, with the app stopped before and after each request.
private struct Cuttable: Wire {
  let inside: Unplugged
  let power: Power
  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    try power.step()
    let answer = try await inside.post(path, body: body, signature: signature)
    try power.step()
    return answer
  }
}

@Test(arguments: [true, false])
func stoppedAtEveryStepTheOldBoxGoesAndTheNewOneStays(isForgotten: Bool) async throws {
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
    let old = try await app().openBox(deliverTo: nil, after: .startFresh)
    try await app().allow(heldPass())
    let other = HeldPhone(server, clock)

    // Deleting, stopped, and asked for again at the next launch.
    wire.plug(false)
    power.cut(after: stopAt)
    try? await app().closeBox()
    power.restore()
    try? await app().closeBox()
    try eraseAllButClosing([keys, local])

    clock.now = noon + 3600
    let box = try await other.open()
    try await other.post.allow(heldPass())
    for name in other.keys.names(startingWith: "") {
      try keys.write(other.keys.read(name), to: name)
    }

    if isForgotten { clock.now = noon + 99 * 86_400 } else { wire.plug(true) }
    wire.forget()
    // Stopped again while closing, then left to finish.
    power.cut(after: stopAt)
    for _ in 0..<2 {
      let post = app()
      _ = isForgotten ? await post.forgetClosingBox() : await post.finishClosingBox()
      power.restore()
    }

    #expect(keyItems(keys.inside) == ["post.keys." + box.number], "\(stopAt)")
    #expect(try await app().box() == box, "\(stopAt)")
    #expect(server.boxes.box(box.number) != nil, "\(stopAt)")
    #expect((server.boxes.box(old.number) == nil) != isForgotten, "\(stopAt)")
    #expect(wire.paths.allSatisfy { $0 == "/close" }, "\(stopAt)")
  }
}
