import Foundation
import Promises
import Sealing
import StandIns
import Testing

@testable import PostOffice

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// The server's own code, running on this machine: `npm run local` in `post-office/`, then these with
/// `POST_OFFICE_URL=http://127.0.0.1:8787`. Without it they're skipped.
private let local = ProcessInfo.processInfo.environment["POST_OFFICE_URL"].flatMap(
  URL.init(string:))

/// Every kind of note, as `SealingTests` has it.
private func everyKind(_ night: Night, at: Date) -> [NoteContent] {
  let window = WindowID(rawValue: "windowkind")
  return Note.allCases.map { .said($0, night: night) } + [
    .turnInAsk(at: at, night: night), .turnInAnswer(yes: true, at: at, night: night),
    .turnInAnswer(yes: false, at: at, night: night), .lend(window, night: night),
    .gift(window, receipt: Data(repeating: 7, count: 5000), again: false),
    .window(WindowLook(window: window, shape: .round, frame: .wood)), .timeZone("Europe/Paris"),
    .goesOutAt(TimeOfDay(23, 10)), .takeDown,
    .gotGift(Data(repeating: 9, count: 32)),
  ]
}

/// Two phones become friends by a link and send each other every kind of note. The same story for the
/// real post office and for the stand-in the friends part is built against.
private struct Story {
  let aditBox: BoxAddress
  let samBox: BoxAddress
  let passes: [WritePass]
}

private func becomeFriendsAndWrite(
  _ adit: any LettersPart, _ sam: any LettersPart, now: Date, wait: (() -> Void)? = nil
) async throws -> Story {
  let night = Night(year: 2027, month: 1, day: 15)
  let look = WindowLook(window: WindowID(rawValue: "snowfield"), shape: .arch, frame: .blue)

  let aditBox = try await adit.openBox(deliverTo: randomBytes(32))
  let invitation = try await adit.invite(look: look, timeZone: nil)
  let linkPass = invitation.pass
  let link = try #require(adit.link(for: invitation))

  // Sam opens the link and hangs one back.
  let invited = try #require(sam.invitation(from: link))
  let samBox = try await sam.openBox(deliverTo: randomBytes(32))
  try await sam.deliverWidgets(to: randomBytes(32))
  let samPass = WritePass(secret: randomBytes(32).urlSafe)
  try await sam.allow(samPass)
  let answer = NoteContent.hello(
    .init(
      box: samBox, pass: samPass, look: look, timeZone: nil,
      answering: invited.answer))
  #expect(
    try await sam.send(answer, to: invited.box, pass: invited.pass, notAfter: now + 86400) == .gone)

  // Every answer is held a few minutes, which a real server can't be hurried through.
  #expect(try await adit.read(friends: []).isEmpty)
  if let wait {
    wait()
    let first = try await adit.read(friends: [])
    #expect(first.map(\.content) == [answer])
    // It comes back until it's done with, then never again.
    #expect(try await adit.read(friends: []) == first)
    try await adit.done(Set(first.map(\.id)))
    #expect(try await adit.read(friends: []).isEmpty)
  }
  let aditPass = WritePass(secret: randomBytes(32).urlSafe)
  try await adit.allow(aditPass)
  try await adit.refuse(linkPass)
  let back = NoteContent.hello(
    .init(box: aditBox, pass: aditPass, look: look, timeZone: nil))
  #expect(try await adit.send(back, to: samBox, pass: samPass, notAfter: now + 86400) == .gone)
  let heard = try await sam.read(friends: [aditBox.publicKey])
  // A greeting can wait, so it isn't there yet.
  #expect(heard.isEmpty)
  try await sam.done(Set(heard.map(\.id)))
  // The link is dead, and its holder can't tell.
  #expect(try await sam.send(answer, to: aditBox, pass: linkPass, notAfter: now + 86400) == .gone)
  #expect(try await adit.read(friends: [samBox.publicKey]).isEmpty)

  // Every kind, each way. A day holds 30 for a pair's direction.
  let kinds = everyKind(night, at: now + 3600)
  var passes = [linkPass, aditPass, samPass]
  for (from, to, sender, box) in [(sam, adit, samBox, aditBox), (adit, sam, aditBox, samBox)] {
    // A pass takes only so many in an hour, so every few of them go by their own.
    for few in stride(from: 0, to: kinds.count, by: 5).map({ kinds.dropFirst($0).prefix(5) }) {
      let pass = WritePass(secret: randomBytes(32).urlSafe)
      try await to.allow(pass)
      passes.append(pass)
      for content in few {
        let sent = try await from.send(content, to: box, pass: pass, notAfter: now + 86400)
        #expect(sent == .gone, "\(content)")
      }
    }
    let got = try await to.read(friends: [sender.publicKey])
    // Only what's read now is there yet. The rest is held.
    #expect(got.count == kinds.count { !$0.mayWait })
    // The sender's key comes out of the seal, proven.
    #expect(got.allSatisfy { $0.sender == sender.publicKey })
    #expect(kinds.allSatisfy { kind in kind.mayWait || got.contains { $0.content == kind } })
    try await to.done(Set(got.map(\.id)))
    #expect(try await to.read(friends: [sender.publicKey]).isEmpty)
  }
  return Story(aditBox: aditBox, samBox: samBox, passes: passes)
}

@Test(.enabled(if: local != nil)) func twoPhonesExchangeEveryKindOfNoteThroughTheServer()
  async throws
{
  let url = try #require(local)
  let wire = URLSessionWire(base: url, patience: patient)
  let now = Date()
  // By day wherever this runs, so nothing is held back.
  var day = Calendar(identifier: .gregorian)
  day.timeZone = try #require(
    TimeZone(secondsFromGMT: (12 - Int(now.timeIntervalSince1970 / 3600) % 24) * 3600))
  let adit = Phone(wire, clock: Clock(now), calendar: day)
  let sam = Phone(wire, clock: Clock(now), calendar: day)
  let story = try await becomeFriendsAndWrite(adit.post, sam.post, now: now)

  try await readEverything(url, secrets: story.passes, boxes: (story.aditBox, story.samBox))

  // Turning Friends off erases the box.
  try await adit.post.closeBox()
  let again = SealedNote(bytes: randomBytes(SealedNote.length), shows: false)
  try await sam.post.leave(again, in: story.aditBox, pass: story.passes[1])
  let after = try await everything(url)
  let kept = try #require(after["now"] as? [String: [[String: Any]]])
  // Gone from every table. What one phone had sent is still Sam's mail, and names nobody.
  #expect(!String(describing: kept).contains(story.aditBox.number))
}

@Test func theStandInTellsTheSameStory() async throws {
  let office = StandInPostOffice()
  let clock = Clock(Date(timeIntervalSince1970: 1_800_014_400))
  let adit = StandInLetters(office, now: { clock.now })
  let sam = StandInLetters(office, now: { clock.now })
  _ = try await becomeFriendsAndWrite(adit, sam, now: clock.now) { clock.now += 16 * 60 }
}

/// The rules a screen is built on, asked of both. The real one talks to a server that always says yes.
@Test(arguments: [false, true])
func bothKeepTheSameRules(standIn: Bool) async throws {
  let clock = Clock()
  let server = Stub()
  let office = StandInPostOffice()
  let letters: any LettersPart =
    standIn
    ? StandInLetters(office, now: { clock.now }, calendar: toronto)
    : Phone(server, clock: clock).post
  // Before there's a box.
  #expect(try await letters.read(friends: []).isEmpty)
  await #expect(throws: PostError.boxGone) { try await letters.allow(pass) }
  #expect(try await letters.send(.takeDown, to: somebody, pass: pass, notAfter: noon + 60) == .not)

  let box = try await letters.openBox(deliverTo: nil)
  // The server, or the way to it, is down.
  server.always(.offline)
  await office.goDown()
  clock.now = moment(1, 15, 23)
  let waits = try await letters.send(.takeDown, to: box, pass: pass, notAfter: moment(1, 16, 12))
  #expect(waits == .waiting)
  #expect(try await letters.failingSince() == moment(1, 15, 23))
  // In the night nothing is asked, and nothing is thrown at a screen that reads.
  clock.now = moment(1, 16, 2)
  #expect(try await letters.read(friends: []).isEmpty)
  await #expect(throws: PostError.notNow) { try await letters.allow(pass) }
  #expect(
    try await letters.send(.takeDown, to: box, pass: pass, notAfter: moment(1, 16, 1)) == .not)
  // Past its time, it's dropped.
  clock.now = moment(1, 16, 13)
  try await letters.flush()
  server.always(.status(204))
  await office.goDown(false)
  try await letters.closeBox()
  #expect(
    try await letters.send(.takeDown, to: box, pass: pass, notAfter: moment(1, 17, 0)) == .not)
}

private func everything(_ url: URL) async throws -> [String: Any] {
  let (data, _) = try await URLSession.shared.data(from: url.appending(path: "everything"))
  return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
}

/// Everything the server ever stored, at every step, everything it sent Apple and everything it
/// logged, read by someone looking for what was said and who said it.
private func readEverything(_ url: URL, secrets: [WritePass], boxes: (BoxAddress, BoxAddress))
  async throws
{
  let all = try await everything(url)
  let text = String(
    decoding: try JSONSerialization.data(withJSONObject: all, options: .sortedKeys), as: UTF8.self)

  #expect((all["logged"] as? [String]) == [])
  let words = [
    "goodnight", "goToBed", "turnIn", "windowkind", "Europe", "snowfield",
    "takeDown",
  ]
  for word in words + secrets.map(\.secret) { #expect(!text.contains(word), "\(word)") }
  // The keys friends seal to never reach the server.
  for key in [boxes.0.publicKey, boxes.1.publicKey] {
    #expect(!text.contains(key.urlSafe) && !text.contains(key.base64EncodedString()))
  }

  // No row anywhere holds both phones: nothing kept says one wrote to the other.
  let steps = try #require(all["stored"] as? [[String: [[String: Any]]]])
  #expect(!steps.isEmpty)
  for step in steps {
    for (table, rows) in step {
      for row in rows {
        let line = String(describing: row)
        #expect(!(line.contains(boxes.0.number) && line.contains(boxes.1.number)), "\(table)")
      }
    }
    for note in step["notes"] ?? [] {
      #expect(Set(note.keys) == ["box", "hash", "note", "seq", "expires", "ready", "push"])
    }
  }
  // Apple hears where to deliver and a sealed note. No box, and nothing about the sender.
  for push in try #require(all["pushes"] as? [[String: Any]]) {
    let line = String(describing: push)
    #expect(!line.contains(boxes.0.number) && !line.contains(boxes.1.number))
  }
}
