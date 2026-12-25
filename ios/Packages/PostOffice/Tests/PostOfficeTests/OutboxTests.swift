import Foundation
import Promises
import Sealing
import Testing

@testable import PostOffice

private func ready() async throws -> (Stub, Phone) {
  let server = Stub()
  let phone = Phone(server)
  _ = try await phone.post.openBox(deliverTo: nil)
  return (server, phone)
}

private let goodnight = NoteContent.said(.goodnight, night: Night(year: 2027, month: 1, day: 15))

private func leaves(_ server: Stub) -> Int { server.paths.filter { $0 == "/leave" }.count }

@Test(arguments: [
  (moment(1, 15, 23, 59), true), (moment(1, 16, 0, 0), false), (moment(1, 16, 2, 30), false),
  (moment(1, 16, 6, 59), false), (moment(1, 16, 7, 0), true), (moment(1, 16, 14, 0), true),
  // The clocks go forward (March 14, 2027) and back (November 7).
  (moment(3, 14, 3, 30), false), (moment(3, 14, 7, 0), true), (moment(11, 7, 1, 30), false),
  (moment(11, 7, 6, 59), false), (moment(11, 7, 7, 0), true),
])
func nothingLeavesInTheSmallHours(at now: Date, may: Bool) {
  #expect(Post.mayGo(at: now, in: toronto) == may)
}

@Test func aNoteWrittenInTheNightWaitsForMorning() async throws {
  let (server, phone) = try await ready()
  let night = moment(1, 16, 2)
  let sent = try await phone.post.send(
    .takeDown, to: somebody, pass: pass, notAfter: night + 2 * 86400, at: night, in: toronto)
  #expect(sent == .waiting)
  try await phone.post.flush(at: moment(1, 16, 6, 59), in: toronto)
  #expect(leaves(server) == 0)
  try await phone.post.flush(at: moment(1, 16, 9), in: toronto)
  try await phone.post.flush(at: moment(1, 16, 9, 1), in: toronto)
  #expect(leaves(server) == 1)
}

@Test func aGoodnightThatMissedItsNightIsNeverSent() async throws {
  let (server, phone) = try await ready()
  server.always(.offline)
  let evening = moment(1, 15, 23)
  let sent = try await phone.post.send(
    goodnight, to: somebody, pass: pass, notAfter: moment(1, 16, 0), at: evening, in: toronto)
  #expect(sent == .waiting)
  #expect(try await phone.post.failingSince() == evening)
  server.always(.status(204))
  let before = leaves(server)
  try await phone.post.flush(at: moment(1, 16, 8), in: toronto)
  #expect(leaves(server) == before)
  // Nor one written after midnight.
  let late = try await phone.post.send(
    goodnight, to: somebody, pass: pass, notAfter: moment(1, 16, 0), at: moment(1, 16, 0, 30),
    in: toronto)
  #expect(late == .not)
  #expect(leaves(server) == before)
}

@Test func notesWaitWhileTheServerIsDownAndGoWhenItIsBack() async throws {
  let (server, phone) = try await ready()
  server.always(.offline)
  for _ in 0..<2 {
    _ = try await phone.post.send(
      .takeDown, to: somebody, pass: pass, notAfter: noon + 86400, at: noon, in: toronto)
  }
  server.always(.status(204))
  let before = leaves(server)
  try await phone.post.flush(at: noon + 3600, in: toronto)
  #expect(leaves(server) == before + 2)
  #expect(try await phone.post.failingSince() == nil)
}

@Test func aNoteNobodyWillTakeIsDroppedAndOneOverTheLimitIsKept() async throws {
  let (server, phone) = try await ready()
  server.reply(.status(403))
  let refused = try await phone.post.send(
    .takeDown, to: somebody, pass: pass, notAfter: noon + 86400, at: noon, in: toronto)
  #expect(refused == .not)
  server.reply(.status(429))
  let many = try await phone.post.send(
    .takeDown, to: somebody, pass: pass, notAfter: noon + 86400, at: noon, in: toronto)
  #expect(many == .waiting)
}
