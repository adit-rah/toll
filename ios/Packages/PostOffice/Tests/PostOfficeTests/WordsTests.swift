import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

// An answer counts only in the server's words, about the box that was asked for.

/// Answers in the server's place once it's told what to say, with `BOX` for the box asked about.
private final class Page: Wire {
  private let server = HolderRule()
  private let state = Mutex((status: 0, body: String?.none, asked: [String]()))
  func say(_ status: Int, _ body: String?) { state.withLock { $0 = (status, body, []) } }
  var asked: [String] { state.withLock { $0.asked } }

  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    struct Asked: Decodable { let box: String }
    let box = try JSONDecoder().decode(Asked.self, from: body).box
    let (status, page) = state.withLock { state in
      state.asked.append(path)
      return (state.status, state.body)
    }
    guard let page else { return try await server.post(path, body: body, signature: signature) }
    return Answer(status: status, body: Data(page.replacingOccurrences(of: "BOX", with: box).utf8))
  }
}

private func words(_ word: String, about box: String = "BOX") -> String {
  #"{"box":"\#(box)","word":"\#(word)","notes":[],"passes":[],"version":7,"now":1}"#
}

private let foreign: [(Int, String)] =
  [
    (200, "<html>Welcome</html>"), (200, ""), (200, "{}"), (200, #"{"notes":[]}"#), (202, ""),
    (204, ""), (0, ""), (403, ""), (403, #"{"error":"refused"}"#), (404, "not found"),
    (404, #"{"error":"boxGone"}"#), (409, #"{"error":"elsewhere"}"#), (410, "<html>Gone</html>"),
    (410, #"{"error":"closed"}"#), (400, ""), (429, ""),
    // The server's words about another box, or with a status that isn't theirs.
    (204, words("closed")), (202, words("ok")), (200, words("moved")), (200, words("gone")),
    (403, words("closed")), (404, words("closed")),
  ]
  + [
    (200, "ok"), (200, "closed"), (410, "closed"), (404, "gone"), (409, "moved"),
    (403, "refused"), (400, "notANote"), (429, "tooMany"),
  ].map { ($0.0, words($0.1, about: "AAAAAAAAAAAAAAAAAAAAAA")) }

@Test(arguments: foreign.indices)
func aForeignPageChangesNothingOnAnyCall(index: Int) async throws {
  let (status, body) = foreign[index]
  let page = Page()
  let phone = Phone(page)
  let box = try await phone.post.openBox(deliverTo: nil)
  try await phone.post.allow(heldPass())
  func synced() -> [String: Data] {
    Dictionary(
      uniqueKeysWithValues: phone.keys.names(startingWith: "").compactMap { name in
        phone.keys.read(name).map { (name, $0) }
      })
  }
  let before = synced()
  page.say(status, body)

  await #expect(throws: PostError.offline) { try await phone.post.allow(heldPass()) }
  let added = synced().filter { before[$0.key] == nil }.keys
  #expect(added.allSatisfy { $0.hasPrefix("post.friend.") })
  let now = synced()
  await #expect(throws: PostError.offline) {
    try await phone.post.leave(
      SealedNote(bytes: Data(count: SealedNote.length), shows: true), in: box,
      pass: WritePass(secret: "p"))
  }
  await #expect(throws: PostError.offline) { _ = try await phone.post.read(friends: []) }
  #expect(synced() == now)
  #expect(try await phone.post.friendsHere() == .here)
  await #expect(throws: PostError.offline) { try await phone.post.closeBox() }
  #expect(await phone.post.goOnClosing([box.number]) == [box.number: .waiting])
  #expect(synced().filter { !$0.key.hasPrefix("post.closing.") } == now)
  #expect(Set(page.asked) == ["/open", "/leave", "/collect", "/close"])
}
