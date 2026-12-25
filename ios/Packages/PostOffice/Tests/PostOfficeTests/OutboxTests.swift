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
  (moment(1, 16, 4, 59), false), (moment(1, 16, 5, 0), true), (moment(1, 16, 14, 0), true),
  // The clocks go forward (March 14, 2027) and back (November 7).
  (moment(3, 14, 3, 30), false), (moment(3, 14, 5, 0), true), (moment(11, 7, 1, 30), false),
  (moment(11, 7, 4, 59), false), (moment(11, 7, 5, 0), true),
])
func nothingReachesAFriendBetweenMidnightAndFive(at now: Date, may: Bool) async throws {
  let server = Stub()
  let phone = Phone(server, clock: Clock(now))
  #expect(Post.mayGo(at: now, in: toronto) == may)
  // Not even by the plain call, which takes a note already sealed.
  let note = SealedNote(bytes: Data(count: SealedNote.length), shows: false)
  let left: Void? = try? await phone.post.leave(note, in: somebody, pass: pass)
  #expect((left != nil) == may)
  #expect(server.asked.isEmpty != may)
}

@Test func itGoesByTheSendersOwnClock() async throws {
  var tokyo = Calendar(identifier: .gregorian)
  tokyo.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
  let server = Stub()
  let note = SealedNote(bytes: Data(count: SealedNote.length), shows: false)
  let there = Phone(server, calendar: tokyo)
  // Noon in Toronto is 2:00 am in Tokyo.
  await #expect(throws: PostError.offline) {
    try await there.post.leave(note, in: somebody, pass: pass)
  }
  #expect(server.asked.isEmpty)
}

@Test func aRetryThatCrossesMidnightStops() async throws {
  let server = Stub()
  server.always(.offline)
  let clock = Clock(moment(1, 15, 23, 59))
  let post = Post(
    wire: server, keys: MemorySafe(), kept: MemorySafe(), now: { clock.now }, calendar: { toronto },
    pause: { _ in clock.now = moment(1, 16, 0, 0) })
  let note = SealedNote(bytes: Data(count: SealedNote.length), shows: false)
  await #expect(throws: PostError.offline) { try await post.leave(note, in: somebody, pass: pass) }
  #expect(server.asked.count == 1)
}

@Test func aNoteWrittenInTheNightWaitsForMorning() async throws {
  let (server, phone) = try await ready()
  let night = moment(1, 16, 2)
  phone.clock.now = night
  let sent = try await phone.post.send(
    .takeDown, to: somebody, pass: pass, notAfter: night + 2 * 86400)
  #expect(sent == .waiting)
  phone.clock.now = moment(1, 16, 4, 59)
  try await phone.post.flush()
  #expect(leaves(server) == 0)
  phone.clock.now = moment(1, 16, 5)
  try await phone.post.flush()
  try await phone.post.flush()
  #expect(leaves(server) == 1)
}

@Test func aGoodnightThatMissedItsNightIsNeverSent() async throws {
  let (server, phone) = try await ready()
  server.always(.offline)
  let evening = moment(1, 15, 23)
  phone.clock.now = evening
  let sent = try await phone.post.send(
    goodnight, to: somebody, pass: pass, notAfter: moment(1, 16, 0))
  #expect(sent == .waiting)
  #expect(try await phone.post.failingSince() == evening)
  server.always(.status(204))
  let before = leaves(server)
  phone.clock.now = moment(1, 16, 8)
  try await phone.post.flush()
  #expect(leaves(server) == before)
  // Nor one written after midnight.
  phone.clock.now = moment(1, 16, 0, 30)
  let late = try await phone.post.send(
    goodnight, to: somebody, pass: pass, notAfter: moment(1, 16, 0))
  #expect(late == .not)
  #expect(leaves(server) == before)
}

@Test func notesWaitWhileTheServerIsDownAndGoWhenItIsBack() async throws {
  let (server, phone) = try await ready()
  server.always(.offline)
  for _ in 0..<2 {
    _ = try await phone.post.send(.takeDown, to: somebody, pass: pass, notAfter: noon + 86400)
  }
  server.always(.status(204))
  let before = leaves(server)
  phone.clock.now = noon + 3600
  try await phone.post.flush()
  #expect(leaves(server) == before + 2)
  #expect(try await phone.post.failingSince() == nil)
}

@Test func aNoteNobodyWillTakeIsDroppedAndOneOverTheLimitIsKept() async throws {
  let (server, phone) = try await ready()
  server.reply(.status(403))
  let refused = try await phone.post.send(
    .takeDown, to: somebody, pass: pass, notAfter: noon + 86400)
  #expect(refused == .not)
  server.reply(.status(429))
  let many = try await phone.post.send(.takeDown, to: somebody, pass: pass, notAfter: noon + 86400)
  #expect(many == .waiting)
}
