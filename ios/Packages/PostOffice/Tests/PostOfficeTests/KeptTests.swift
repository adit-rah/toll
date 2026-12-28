import Foundation
import Promises
import Sealing
import Testing

@testable import PostOffice

private func newPass() -> WritePass { WritePass(secret: randomBytes(32).urlSafe) }
private let look = WindowLook(window: WindowID(rawValue: "hills"), shape: .arch, frame: .blue)

@Test func whatIsRememberedIsThereUntilTheirPassIsCancelled() async throws {
  let phone = Phone(Stub())
  _ = try await phone.post.openBox(deliverTo: nil)
  let (one, two) = (newPass(), newPass())
  try await phone.post.allow(one)
  try await phone.post.allow(two)
  #expect(try await phone.post.remembered().isEmpty)
  try await phone.post.remember(Data("first".utf8), for: one)
  try await phone.post.remember(Data("again".utf8), for: one)
  try await phone.post.remember(Data("other".utf8), for: two)
  let both: Set = [Data("again".utf8), Data("other".utf8)]
  #expect(Set(try await phone.post.remembered()) == both)

  try await phone.post.refuse(one)
  #expect(try await phone.post.remembered() == [Data("other".utf8)])
  // Gone from the Keychain too, and not to be put back.
  let kept = phone.keys.names(startingWith: "post.friend.").compactMap { phone.keys.read($0) }
  #expect(!kept.contains { (try? JSONDecoder().decode(Data.self, from: $0)) == Data("again".utf8) })
  try await phone.post.remember(Data("late".utf8), for: one)
  #expect(try await phone.post.remembered() == [Data("other".utf8)])
}

@Test func onlyAnAllowedPassHasSomethingRemembered() async throws {
  let phone = Phone(Stub())
  _ = try await phone.post.openBox(deliverTo: nil)
  let pass = newPass()
  await #expect(throws: PostError.refused) {
    try await phone.post.remember(Data([1]), for: pass)
  }
  try await phone.post.allow(pass)
  await #expect(throws: PostError.notANote) {
    try await phone.post.remember(Data(count: 4097), for: pass)
  }
}

@Test func endingAPassLeavesLinksAndRemovingEndsThem() async throws {
  let server = Stub()
  let phone = Phone(server)
  _ = try await phone.post.openBox(deliverTo: nil)
  let (gone, other) = (newPass(), newPass())
  try await phone.post.allow(gone)
  try await phone.post.allow(other)
  let link = try await phone.post.invite(look: look, timeZone: nil)

  try await phone.post.end(gone)
  #expect(try await phone.post.isCancelled(gone))
  #expect(try await !phone.post.isCancelled(link.pass))
  #expect(server.asked.last?.fields.contains(Digest.of(gone.secret)) == true)

  // Removed after all, the same pass takes the links with it.
  try await phone.post.refuse(gone)
  #expect(try await phone.post.isCancelled(link.pass))
}

@Test func whatWaitsForSomeoneLeftNeverGoes() async throws {
  let server = Stub()
  let phone = Phone(server)
  _ = try await phone.post.openBox(deliverTo: nil)
  server.always(.offline)
  let waiting = try await phone.post.send(.takeDown, to: somebody, pass: pass, notAfter: noon + 600)
  #expect(waiting == .waiting)
  try await phone.post.dropWaiting(to: somebody)
  #expect(try await phone.post.failingSince() == nil)
  server.always(.status(204))
  let before = server.paths.count
  try await phone.post.retryAll()
  #expect(!server.paths.dropFirst(before).contains("/leave"))
}
