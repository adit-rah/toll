import Foundation
import Promises
import Synchronization
import Testing

@testable import PostOffice

// Two iPhones with one iCloud Keychain, and "Delete everything" on one of them. Each test states a
// promise, and fails while it doesn't hold.

/// Something between this iPhone and the server that answers in its place, once told to.
private final class Between: Wire {
  private let server: any Wire
  private let state = Mutex((on: true, answer: Answer?.none))
  init(_ server: any Wire) { self.server = server }
  func plug(_ on: Bool) { state.withLock { $0.on = on } }
  func say(_ answer: Answer?) { state.withLock { $0.answer = answer } }

  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    let (on, answer) = state.withLock { $0 }
    guard on else { throw URLError(.notConnectedToInternet) }
    if let answer { return answer }
    return try await server.post(path, body: body, signature: signature)
  }
}

private struct Pair {
  let server = HolderRule()
  let clock = Clock(noon)
  let iCloud = MemorySafe()
  let way: Between
  /// The one that deletes, and the other.
  let mine: Post
  let other: Post

  init() {
    way = Between(server)
    mine = Self.phone(way, iCloud, clock)
    other = Self.phone(server, iCloud, clock)
  }

  static func phone(_ wire: any Wire, _ keys: MemorySafe, _ clock: Clock) -> Post {
    Post(
      wire: wire, keys: keys, kept: MemorySafe(), links: links, now: { clock.now },
      calendar: { toronto }, pause: { _ in })
  }

  func opened() async throws -> BoxAddress {
    let box = try await mine.openBox(deliverTo: nil, after: .startFresh)
    try await mine.allow(heldPass())
    return box
  }
}

private struct Said: Sendable, CustomStringConvertible {
  let status: Int
  let body: String
  var answer: Answer { Answer(status: status, body: Data(body.utf8)) }
  var description: String { "\(status) \(body)" }
}

private let notTheServer = [
  Said(status: 200, body: "<html>Welcome to our wifi</html>"), Said(status: 200, body: ""),
  Said(status: 200, body: "{}"), Said(status: 202, body: ""),
  // What the phone makes of an answer that isn't HTTP.
  Said(status: 0, body: ""),
  Said(status: 410, body: "<html>Gone</html>"), Said(status: 410, body: ""),
]

/// Friends is on the other iPhone, and this one is on a hotel's wifi.
@Test(arguments: notTheServer)
private func aPageInTheWayTakesNothingFromTheOtherIPhone(_ said: Said) async throws {
  let pair = Pair()
  let box = try await pair.opened()
  _ = try await pair.other.openBox(deliverTo: nil, after: .startFresh)
  let keys = pair.iCloud.read("post.keys." + box.number)
  pair.way.say(said.answer)
  try? await pair.mine.closeBox()
  pair.way.say(nil)
  #expect(pair.iCloud.read("post.keys." + box.number) == keys)
  #expect(try await pair.other.friendsHere() == .here)
  _ = try await pair.other.read(friends: [])
  #expect(pair.server.boxes.box(box.number) != nil)
}

/// The same page, met while only looking for notes.
@Test func aGonePageWhileReadingDoesNotTurnFriendsOff() async throws {
  let pair = Pair()
  let box = try await pair.opened()
  pair.way.say(Answer(status: 410, body: Data("<html>Gone</html>".utf8)))
  _ = try? await pair.mine.read(friends: [])
  pair.way.say(nil)
  #expect(try await pair.mine.friendsHere() == .here)
  _ = try await pair.mine.read(friends: [])
  #expect(pair.server.boxes.box(box.number) != nil)
}

/// The server's `refused` is about the signature, which is lost if something drops or changes a header.
/// It says nothing about the box being closed or gone.
@Test func aRefusedSignatureIsNotAClosedBox() async throws {
  let pair = Pair()
  let box = try await pair.opened()
  pair.way.say(Answer(status: 403, body: Data(#"{"error":"refused"}"#.utf8)))
  await #expect(throws: PostError.self) { try await pair.mine.closeBox() }
  #expect(pair.server.boxes.box(box.number) != nil)
  #expect(pair.iCloud.read("post.keys." + box.number) != nil)
}

/// Deleted here without internet, then taken over by the other iPhone. Starting Friends here again looks
/// like starting anew, with no word of the other iPhone.
@Test func settingUpAgainDoesNotTakeTheBoxFromTheOtherIPhone() async throws {
  let pair = Pair()
  let box = try await pair.opened()
  pair.way.plug(false)
  await #expect(throws: PostError.offline) { try await pair.mine.closeBox() }
  _ = try await pair.other.openBox(deliverTo: nil, after: .startFresh)
  pair.way.plug(true)
  #expect(try await pair.mine.friendsHere() == .notFound)
  _ = try? await pair.mine.openBox(deliverTo: nil, after: .startFresh)
  _ = try await pair.other.read(friends: [])
  #expect(try await pair.other.friendsHere() == .here)
  #expect(pair.server.boxes.box(box.number) != nil)
}

/// With iCloud Keychain turned off meanwhile the keys are gone from here, and the box is still there.
@Test func aBoxNobodyClosedIsNotSaidToBeClosed() async throws {
  let pair = Pair()
  let box = try await pair.opened()
  pair.way.plug(false)
  await #expect(throws: PostError.offline) { try await pair.mine.closeBox() }
  for name in pair.iCloud.names(startingWith: "") { pair.iCloud.write(nil, to: name) }
  pair.way.plug(true)
  let isClosed = await pair.mine.finishClosingBox()
  #expect(isClosed == (pair.server.boxes.box(box.number) == nil))
}

/// This iPhone started fresh while iCloud was hours late. The older box's keys come just before
/// everything is deleted here, and the other iPhone is still using it.
@Test func deletingDoesNotCloseAnOlderBoxTheOtherIPhoneUses() async throws {
  let pair = Pair()
  let used = try await pair.other.openBox(deliverTo: nil, after: .startFresh)
  try await pair.other.allow(heldPass())
  let late = MemorySafe()
  pair.clock.now += 3600
  let mine = Pair.phone(pair.server, late, pair.clock)
  _ = try await mine.openBox(deliverTo: nil, after: .startFresh)
  late.write(
    pair.iCloud.read("post.keys." + used.number), to: "post.keys." + used.number)
  try? await mine.closeBox()
  #expect(pair.server.boxes.box(used.number) != nil)
}

/// The other iPhone hasn't heard from iCloud that the box was closed, and tries to use it.
@Test func aClosedBoxsKeysAreNotWrittenAgainByALateIPhone() async throws {
  let pair = Pair()
  _ = try await pair.opened()
  let late = MemorySafe()
  for name in pair.iCloud.names(startingWith: "") { late.write(pair.iCloud.read(name), to: name) }
  let other = Pair.phone(pair.server, late, pair.clock)
  try await pair.mine.closeBox()
  let before = late.read("post.box")
  await #expect(throws: PostError.boxGone) {
    _ = try await other.openBox(deliverTo: nil, after: .startFresh)
  }
  // Anything written now is newer than the deletion, so iCloud keeps it.
  #expect(late.read("post.box") == nil || late.read("post.box") == before)
}
