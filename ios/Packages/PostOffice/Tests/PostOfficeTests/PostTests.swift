import Foundation
import Promises
import Sealing
import Testing

@testable import PostOffice

@Test func someoneWhoNeverInvitesAnyoneNeverConnects() async throws {
  let server = Stub()
  let phone = Phone(server)
  await #expect(throws: PostError.boxGone) { _ = try await phone.post.collect() }
  #expect(try await phone.post.read(friends: []).isEmpty)
  await #expect(throws: PostError.boxGone) { try await phone.post.allow(pass) }
  await #expect(throws: PostError.boxGone) { try await phone.post.refuse(pass) }
  try await phone.post.deliverWidgets(to: Data([1]))
  try await phone.post.retryAll()
  try await phone.post.closeBox()
  let sent = try await phone.post.send(.takeDown, to: somebody, pass: pass, notAfter: noon + 60)
  #expect(sent == .not)
  #expect(server.asked.isEmpty)
}

@Test func openingSignsAndSendsOnlyHashesOfPasses() async throws {
  let server = Stub()
  let phone = Phone(server)
  let address = try await phone.post.openBox(deliverTo: Data([0xab, 0x01]))
  try await phone.post.allow(pass)
  #expect(server.paths == ["/open", "/open"])
  #expect(server.asked.allSatisfy { $0.signature != nil && !$0.fields.contains(pass.secret) })
  #expect(server.asked[1].fields.contains(Digest.of(pass.secret)))
  #expect(server.asked[0].fields.contains("\"alert\":\"ab01\""))
  // This phone's addresses go with every change, so a box made again has them.
  #expect(server.asked[1].fields.contains("\"alert\":\"ab01\""))
  // The key friends seal to is never sent.
  #expect(server.asked.allSatisfy { !$0.fields.contains(address.publicKey.urlSafe) })
  // Opening again with nothing new keeps the box, and asks the server all the same: the person has
  // just chosen this iPhone.
  #expect(try await phone.post.openBox(deliverTo: nil) == address)
  #expect(server.paths == ["/open", "/open", "/open"])
}

@Test func openingTwiceAtOnceMakesOneBox() async throws {
  let phone = Phone(Stub())
  async let one = phone.post.openBox(deliverTo: nil)
  async let two = phone.post.openBox(deliverTo: nil)
  let (first, second) = try await (one, two)
  #expect(first == second)
}

@Test(arguments: [
  (400, "", PostError.notANote), (403, "", .refused), (404, #"{"error":"boxGone"}"#, .boxGone),
  (404, "not found", .offline), (429, "", .tooMany), (500, "", .offline), (401, "", .offline),
])
func eachAnswerIsUnderstood(status: Int, body: String, error: PostError) async throws {
  let server = Stub()
  server.always(.status(status, body))
  let note = SealedNote(bytes: Data(count: SealedNote.length), shows: false)
  await #expect(throws: error) {
    try await Phone(server).post.leave(note, in: somebody, pass: pass)
  }
}

@Test func nothingComingBackIsTriedThreeTimesAndARefusalOnce() async throws {
  let server = Stub()
  let phone = Phone(server)
  let note = SealedNote(bytes: Data(count: SealedNote.length), shows: false)
  server.reply(.offline, .status(503), .status(204))
  try await phone.post.leave(note, in: somebody, pass: pass)
  #expect(server.paths.count == 3)
  server.always(.offline)
  await #expect(throws: PostError.offline) {
    try await phone.post.leave(note, in: somebody, pass: pass)
  }
  #expect(server.paths.count == 6)
  server.always(.status(403))
  await #expect(throws: PostError.refused) {
    try await phone.post.leave(note, in: somebody, pass: pass)
  }
  #expect(server.paths.count == 7)
}

@Test func aPassCancelledOfflineIsCancelledBeforeAnythingIsCollected() async throws {
  let server = Stub()
  let phone = Phone(server)
  _ = try await phone.post.openBox(deliverTo: nil)
  try await phone.post.allow(pass)
  server.always(.offline)
  await #expect(throws: PostError.offline) { try await phone.post.refuse(pass) }
  server.always(.status(204))
  server.reply(.status(204), .status(200, #"{"notes":[]}"#))
  _ = try await phone.post.collect()
  #expect(server.paths.suffix(2) == ["/open", "/collect"])
  #expect(server.asked[server.asked.count - 2].fields.contains("\"passes\":[]"))
}

@Test func aBoxErasedAfterMonthsAwayComesBackAsItWas() async throws {
  let server = Stub()
  let phone = Phone(server)
  let address = try await phone.post.openBox(deliverTo: nil)
  phone.clock.now = noon + 91 * 86400
  server.reply(.status(404, #"{"error":"boxGone"}"#))
  #expect(try await phone.post.collect().isEmpty)
  #expect(server.paths.suffix(2) == ["/collect", "/open"])
  #expect(server.asked.last?.fields.contains(address.number) == true)
}

@Test func turningFriendsOffOfflineStillClosesLaterAndThenGoesSilent() async throws {
  let server = Stub()
  let phone = Phone(server)
  let address = try await phone.post.openBox(deliverTo: nil)
  server.reply(.offline, .offline, .offline)
  _ = try await phone.post.send(.takeDown, to: somebody, pass: pass, notAfter: noon + 86400)
  server.always(.offline)
  await #expect(throws: PostError.offline) { try await phone.post.closeBox() }
  #expect(try await phone.post.box() == nil)
  #expect(phone.kept.read(Post.outboxName) == nil)
  server.always(.status(204))
  let before = server.paths.count
  await #expect(throws: PostError.boxGone) { _ = try await phone.post.collect() }
  #expect(server.paths.dropFirst(before) == ["/close"])
  #expect(phone.keys.read(Post.boxName) == nil)
  #expect(try await phone.post.read(friends: []).isEmpty)
  try await phone.post.retryAll()
  #expect(server.paths.count == before + 1)
  // Friends again is a new box, with nothing of the old one.
  #expect(try await phone.post.openBox(deliverTo: nil).number != address.number)
}

@Test func aPhoneWithAWrongClockIsToldTheTimeAndTriesAgain() async throws {
  let server = Stub()
  server.reply(.status(401, #"{"error":"stale","now":\#(Int(noon.timeIntervalSince1970) + 7200)}"#))
  _ = try await Phone(server).post.openBox(deliverTo: nil)
  #expect(server.paths == ["/open", "/open"])
  #expect(server.asked[1].fields.contains("\"stamp\":\(Int(noon.timeIntervalSince1970) + 7200)"))
}

private struct Locked: Safe {
  struct Shut: Error {}
  func read(_ name: String) throws -> Data? { throw Shut() }
  func names(startingWith prefix: String) throws -> [String] { throw Shut() }
  func write(_ data: Data?, to name: String) throws {
    Issue.record("wrote over what it couldn't read")
  }
}

@Test func whatCannotBeReadIsNeverWrittenOver() async {
  let server = Stub()
  let post = Post(
    wire: server, keys: Locked(), kept: Locked(), links: links, now: { noon }, pause: { _ in })
  await #expect(throws: PostError.offline) { _ = try await post.openBox(deliverTo: nil) }
  await #expect(throws: PostError.offline) { try await post.closeBox() }
  #expect(server.asked.isEmpty)
}

@Test func leavingANoteSaysNothingAboutTheSender() async throws {
  let server = Stub()
  let phone = Phone(server)
  _ = try await phone.post.openBox(deliverTo: Data([1, 2, 3, 4, 5, 6, 7, 8]))
  try await phone.post.leave(
    SealedNote(bytes: Data(count: SealedNote.length), shows: true), in: somebody, pass: pass)
  let asked = try #require(server.asked.last)
  #expect(asked.signature == nil)
  let fields = try JSONSerialization.jsonObject(with: Data(asked.fields.utf8)) as? [String: Any]
  #expect(Set(fields?.keys.map { $0 } ?? []) == ["box", "pass", "note", "shows"])
}

@Test func aPhoneThatIsBehindSaysItsOneChangeAgainOnWhatIsThere() async throws {
  let server = Stub()
  let phone = Phone(server)
  _ = try await phone.post.openBox(deliverTo: nil)
  let theirs = Digest.of("another")
  server.reply(.status(409, #"{"error":"old","version":7,"passes":["\#(theirs)"]}"#))
  try await phone.post.allow(pass)
  #expect(server.asked.last?.fields.contains(theirs) == true)
  #expect(server.asked.last?.fields.contains(Digest.of(pass.secret)) == true)
  #expect(server.asked.last?.fields.contains("\"version\":7") == true)
  // Once only: a box that keeps changing is tried again later.
  server.always(.status(409, #"{"error":"old","version":9,"passes":[]}"#))
  let before = server.paths.count
  await #expect(throws: PostError.offline) { try await phone.post.refuse(pass) }
  #expect(server.paths.count == before + 2)
}
