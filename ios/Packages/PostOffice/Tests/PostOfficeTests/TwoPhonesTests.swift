import Foundation
import Promises
import Sealing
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
    .gift(window, receipt: Data(repeating: 7, count: 5000)),
    .window(WindowLook(window: window, shape: .round, frame: .wood)), .timeZone("Europe/Paris"),
    .goesOutAt(TimeOfDay(23, 10)), .takeDown,
  ]
}

@Test(.enabled(if: local != nil)) func twoPhonesBecomeFriendsAndExchangeEveryKindOfNote()
  async throws
{
  let url = try #require(local)
  let wire = URLSessionWire(base: url)
  let now = Date()
  // By day wherever this runs, so nothing is held back.
  var day = Calendar(identifier: .gregorian)
  day.timeZone = try #require(
    TimeZone(secondsFromGMT: (12 - Int(now.timeIntervalSince1970 / 3600) % 24) * 3600))
  let adit = Phone(wire, now: { Date() })
  let sam = Phone(wire, now: { Date() })
  let night = Night(year: 2027, month: 1, day: 15)
  let look = WindowLook(window: WindowID(rawValue: "snowfield"), shape: .arch, frame: .blue)

  let aditToken = randomBytes(32)
  let samToken = randomBytes(32)
  let aditBox = try await adit.post.openBox(deliverTo: aditToken)
  let linkPass = WritePass(secret: randomBytes(32).urlSafe)
  try await adit.post.allow(linkPass)
  let link = try Invitation(
    look: look, name: "Aditname", box: aditBox, pass: linkPass, timeZone: nil
  )
  .link(from: try #require(URL(string: "https://example.invalid/w")))

  // Sam opens the link and hangs one back.
  let invited = try #require(Invitation(link: link))
  let samBox = try await sam.post.openBox(deliverTo: samToken)
  try await sam.post.deliverWidgets(to: randomBytes(32))
  let samPass = WritePass(secret: randomBytes(32).urlSafe)
  try await sam.post.allow(samPass)
  let answer = NoteContent.hello(
    .init(name: "Samname", box: samBox, pass: samPass, look: look, timeZone: nil))
  #expect(
    try await sam.post.send(
      answer, to: invited.box, pass: invited.pass, notAfter: now + 86400, at: now, in: day)
      == .gone)

  let first = try await adit.post.read(friends: [], at: now)
  #expect(first.map(\.content) == [answer])
  let aditPass = WritePass(secret: randomBytes(32).urlSafe)
  try await adit.post.allow(aditPass)
  try await adit.post.refuse(linkPass)
  let back = NoteContent.hello(
    .init(name: "Aditname", box: aditBox, pass: aditPass, look: look, timeZone: nil))
  _ = try await adit.post.send(
    back, to: samBox, pass: samPass, notAfter: now + 86400, at: now, in: day)
  #expect(try await sam.post.read(friends: [aditBox.publicKey], at: now).map(\.content) == [back])
  // The link is dead.
  let again = SealedNote(bytes: randomBytes(SealedNote.length), shows: false)
  await #expect(throws: PostError.refused) {
    try await sam.post.leave(again, in: aditBox, pass: linkPass)
  }

  // Every kind, each way. A day holds 30 for a pair's direction.
  let kinds = everyKind(night, at: now + 3600)
  for (from, to, sender, box, pass) in [
    (sam, adit, samBox, aditBox, aditPass), (adit, sam, aditBox, samBox, samPass),
  ] {
    for content in kinds {
      let sent = try await from.post.send(
        content, to: box, pass: pass, notAfter: now + 86400, at: now, in: day)
      #expect(sent == .gone, "\(content)")
    }
    let got = try await to.post.read(friends: [sender.publicKey], at: now)
    #expect(got.count == kinds.count)
    // The sender's key comes out of the seal, proven.
    #expect(got.allSatisfy { $0.sender == sender.publicKey })
    #expect(kinds.allSatisfy { kind in got.contains { $0.content == kind } })
    #expect(try await to.post.collect().isEmpty)
  }

  try await readEverything(url, secrets: [linkPass, aditPass, samPass], boxes: (aditBox, samBox))

  // Turning Friends off erases the box.
  try await adit.post.closeBox()
  await #expect(throws: PostError.boxGone) {
    try await sam.post.leave(again, in: aditBox, pass: aditPass)
  }
  let after = try await everything(url)
  let kept = try #require(after["now"] as? [String: [[String: Any]]])
  // Gone from every table. What Adit had sent is still Sam's mail, and names nobody.
  #expect(!String(describing: kept).contains(aditBox.number))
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
    "Aditname", "Samname", "goodnight", "goToBed", "turnIn", "windowkind", "Europe", "snowfield",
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
    for note in step["notes"] ?? [] { #expect(Set(note.keys) == ["box", "note", "expires"]) }
  }
  // Apple hears where to deliver and a sealed note. No box, and nothing about the sender.
  for push in try #require(all["pushes"] as? [[String: Any]]) {
    let line = String(describing: push)
    #expect(!line.contains(boxes.0.number) && !line.contains(boxes.1.number))
  }
}
