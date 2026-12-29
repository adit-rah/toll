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
func nothingIsAskedOfTheServerBetweenMidnightAndFive(at now: Date, may: Bool) async throws {
  let server = Stub()
  let phone = Phone(server, clock: Clock(now))
  #expect(Post.mayGo(at: now, in: toronto) == may)
  // Not even by the plain call, which takes a note already sealed.
  let note = SealedNote(bytes: Data(count: SealedNote.length), shows: false)
  let left: Void? = try? await phone.post.leave(note, in: somebody, pass: pass)
  #expect((left != nil) == may)
  #expect(server.asked.isEmpty != may)
}

/// Both nights the clocks change, and the last minute on each side.
@Test(arguments: [
  moment(3, 14, 0, 0), moment(3, 14, 1, 59), moment(3, 14, 3, 0), moment(3, 14, 4, 59),
  moment(11, 7, 0, 0), moment(11, 7, 1, 30), moment(11, 7, 1, 30) + 3600, moment(11, 7, 4, 59),
])
func openingTheAppInTheNightLeavesNoTraceButARemovalAndClosingGoAtOnce(at night: Date) async throws
{
  let (server, phone) = try await ready()
  let address = try await phone.post.openBox(deliverTo: Data([9]))
  let before = server.asked.count
  phone.clock.now = night
  #expect(try await phone.post.read(friends: []).isEmpty)
  await #expect(throws: PostError.notNow) { _ = try await phone.post.collect() }
  try await phone.post.flush()
  // A tap on "use it here" needs the server's word, so at night it says it can't, and asks nothing.
  await #expect(throws: PostError.notNow) { _ = try await phone.post.openBox(deliverTo: Data([9])) }
  await #expect(throws: PostError.notNow) { _ = try await phone.post.openBox(deliverTo: nil) }
  await #expect(throws: PostError.notNow) { _ = try await phone.post.openBox(deliverTo: Data([8])) }
  await #expect(throws: PostError.notNow) { try await phone.post.allow(pass) }
  await #expect(throws: PostError.notNow) { try await phone.post.deliverWidgets(to: Data([7])) }
  let sent = try await phone.post.send(written, to: somebody, pass: pass, notAfter: night + 86400)
  #expect(sent == .waiting)
  #expect(server.asked.count == before)
  // A removal and turning Friends off are all that go.
  try await phone.post.refuse(pass)
  #expect(server.paths.dropFirst(before) == ["/open"])
  #expect(server.asked.last?.fields.contains("\"passes\":[]") == true)
  #expect(server.asked.last?.fields.contains("alert") == false)
  try await phone.post.closeBox()
  #expect(server.paths.dropFirst(before) == ["/open", "/close"])
}

@Test func whatChangedInTheNightIsToldInTheMorning() async throws {
  let (server, phone) = try await ready()
  phone.clock.now = moment(1, 16, 3)
  await #expect(throws: PostError.notNow) { try await phone.post.allow(pass) }
  phone.clock.now = moment(1, 16, 5)
  _ = try await phone.post.read(friends: [])
  #expect(server.paths.suffix(2) == ["/open", "/collect"])
  #expect(server.asked[server.asked.count - 2].fields.contains(Digest.of(pass.secret)))
}

@Test func itGoesByTheSendersOwnClock() async throws {
  var tokyo = Calendar(identifier: .gregorian)
  tokyo.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
  let server = Stub()
  let note = SealedNote(bytes: Data(count: SealedNote.length), shows: false)
  let there = Phone(server, calendar: tokyo)
  // Noon in Toronto is 2:00 am in Tokyo.
  await #expect(throws: PostError.notNow) {
    try await there.post.leave(note, in: somebody, pass: pass)
  }
  #expect(server.asked.isEmpty)
}

@Test func aRetryThatCrossesMidnightStops() async throws {
  let server = Stub()
  server.always(.offline)
  let clock = Clock(moment(1, 15, 23, 59))
  let post = Post(
    wire: server, keys: MemorySafe(), kept: MemorySafe(), links: links, now: { clock.now },
    calendar: { toronto },
    pause: { _ in clock.now = moment(1, 16, 0, 0) })
  let note = SealedNote(bytes: Data(count: SealedNote.length), shows: false)
  await #expect(throws: PostError.notNow) { try await post.leave(note, in: somebody, pass: pass) }
  #expect(server.asked.count == 1)
}

@Test func aNoteWrittenInTheNightWaitsForMorning() async throws {
  let (server, phone) = try await ready()
  let night = moment(1, 16, 2)
  phone.clock.now = night
  let sent = try await phone.post.send(
    written, to: somebody, pass: pass, notAfter: night + 2 * 86400)
  #expect(sent == .waiting)
  phone.clock.now = moment(1, 16, 4, 59)
  try await phone.post.flush()
  #expect(leaves(server) == 0)
  // And not by itself then either: with the next tap that sends.
  phone.clock.now = moment(1, 16, 5)
  try await phone.post.flush()
  #expect(leaves(server) == 0)
  _ = try await phone.post.send(written, to: somebody, pass: pass, notAfter: night + 2 * 86400)
  #expect(leaves(server) == 2)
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

/// The server drops what's over its limits without a word, so none is handed to it.
@Test func whatIsOverTheLimitsWaitsOnThePhone() async throws {
  let (server, phone) = try await ready()
  let send = {
    try await phone.post.send(.takeDown, to: somebody, pass: pass, notAfter: noon + 4 * 86400)
  }
  for _ in 0..<Numbers.notesAnHour { #expect(try await send() == .gone) }
  #expect(try await send() == .waiting)
  phone.clock.now = noon + 2 * 3600
  // The one that waited goes with the next.
  for _ in 0..<(Numbers.notesADay - Numbers.notesAnHour - 1) { #expect(try await send() == .gone) }
  #expect(try await send() == .waiting)
  #expect(leaves(server) == Numbers.notesADay)
  // A day and a bit later, what waited goes.
  phone.clock.now = noon + 30 * 3600
  try await phone.post.flush()
  #expect(leaves(server) == Numbers.notesADay + 1)
}

@Test func whatCanWaitIsHeldTheFirstTimeAndAgain() async throws {
  let (server, phone) = try await ready()
  _ = try await phone.post.openBox(deliverTo: nil)
  let later = phone.clock.now + 86400
  server.always(.offline)
  #expect(
    try await phone.post.send(.takeDown, to: somebody, pass: pass, notAfter: later) == .waiting)
  server.always(.status(204))
  let before = leaves(server)
  try await phone.post.flush()
  _ = try await phone.post.send(.takeDown, to: somebody, pass: pass, notAfter: later)
  let asked = server.asked.filter { $0.path == "/leave" }.dropFirst(before)
  #expect(asked.map { $0.fields.contains("held") } == [true, true])
}

@Test func whatCanWaitGoesAtNightToBeHeld() async throws {
  let (server, phone) = try await ready()
  _ = try await phone.post.openBox(deliverTo: nil)
  let night = moment(1, 16, 2)
  phone.clock.now = night
  let sent = try await phone.post.send(.takeDown, to: somebody, pass: pass, notAfter: night + 86400)
  #expect(sent == .gone)
  #expect(server.asked.last { $0.path == "/leave" }?.fields.contains("held") == true)
}

@Test(arguments: [0, 8])
func anAnsweredLinksPassStopsBeingALinks(daysLater: Int) async throws {
  let (server, phone) = try await ready()
  _ = try await phone.post.openBox(deliverTo: nil)
  let look = WindowLook(window: .rooftops, shape: .panes, frame: .white)
  let invitation = try await phone.post.invite(look: look, timeZone: nil)
  let hash = Digest.of(invitation.pass.secret)
  func said() -> String { server.asked.last { $0.path == "/open" }?.fields ?? "" }
  #expect(said().contains("\"until\":{\"\(hash)\":"))
  phone.clock.now += Double(daysLater) * 86400
  try await phone.post.remember(Data([1]), for: invitation.pass)
  #expect(
    said().contains("\"until\":{}") && said().contains("\"passes\":[") && said().contains(hash))
  #expect(try await phone.post.remembered() == [Data([1])])
}

@Test func somethingWrittenWaitsForATapThatSendsAtOnce() async throws {
  let (server, phone) = try await ready()
  _ = try await phone.post.openBox(deliverTo: nil)
  let later = phone.clock.now + 86400
  let written = NoteContent.said(.goodnight, night: Night(year: 2027, month: 1, day: 1))
  server.always(.offline)
  #expect(
    try await phone.post.send(written, to: somebody, pass: pass, notAfter: later) == .waiting)
  server.always(.status(204))
  let before = leaves(server)
  // Neither by itself nor with something that's held.
  try await phone.post.flush()
  _ = try await phone.post.send(.takeDown, to: somebody, pass: pass, notAfter: later)
  #expect(leaves(server) == before + 1)
  #expect(try await phone.post.isWaiting(to: somebody, writtenOnly: true))
  _ = try await phone.post.send(written, to: somebody, pass: pass, notAfter: later)
  #expect(leaves(server) == before + 3)
  #expect(try await !phone.post.isWaiting(to: somebody, writtenOnly: false))
}
