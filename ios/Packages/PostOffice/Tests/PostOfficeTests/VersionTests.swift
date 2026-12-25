import Foundation
import Promises
import Sealing
import Testing

@testable import PostOffice

/// Adds what a later version might to every item whose name starts with `prefix`.
private func laterWrote(_ safe: MemorySafe, _ prefix: String, _ field: String = "later") throws {
  for name in safe.names(startingWith: prefix) {
    let data = try #require(safe.read(name))
    var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    object[field] = "kept"
    try safe.write(JSONSerialization.data(withJSONObject: object), to: name)
  }
}

private func has(_ safe: MemorySafe, _ name: String, _ field: String) throws -> Bool {
  let data = try #require(safe.read(name))
  let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
  return object?[field] != nil
}

@Test func anOlderPhoneWritingBackKeepsWhatItDoesNotKnow() async throws {
  let phone = Phone(Stub())
  _ = try await phone.post.openBox(deliverTo: nil)
  try laterWrote(phone.keys, "post.box")
  try await phone.post.allow(WritePass(secret: randomBytes(32).urlSafe))
  #expect(try has(phone.keys, "post.box", "later"))
}

@Test func oneItemThatCannotBeReadCostsThatItemAlone() async throws {
  let phone = Phone(Stub())
  _ = try await phone.post.openBox(deliverTo: nil)
  let (one, two) = (
    WritePass(secret: randomBytes(32).urlSafe), WritePass(secret: randomBytes(32).urlSafe)
  )
  for pass in [one, two] {
    try await phone.post.allow(pass)
    try await phone.post.remember(Data("about".utf8), for: pass)
  }
  try await phone.post.refuse(one)
  let removal = try #require(phone.keys.names(startingWith: "post.removed.").first)
  try phone.keys.write(Data("?".utf8), to: removal)
  // Still removed, and the other is still there.
  #expect(try await phone.post.remembered() == [Data("about".utf8)])
  try await phone.post.remember(Data("late".utf8), for: one)
  #expect(try await phone.post.remembered() == [Data("about".utf8)])
}
