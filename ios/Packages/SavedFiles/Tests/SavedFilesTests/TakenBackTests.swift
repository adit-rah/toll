import Foundation
import PostOffice
import Promises
import Testing

@testable import SavedFiles

/// Friends taken back on the iPhone that deleted everything, while the deletion's note still names the
/// box. Each test states a promise, and fails while it doesn't hold, but for those marked held.
struct TakenBackTests {
  /// The server does what's asked, and its answer to a move never comes.
  private struct LosesMoves: Wire {
    struct Lost: Error {}
    let server: BoxServer
    func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
      let answer = try await server.post(path, body: body, signature: signature)
      if path == "/open", String(decoding: body, as: UTF8.self).contains("\"take\":true") {
        throw Lost()
      }
      return answer
    }
  }

  private static func later(_ wire: any Wire, _ keys: MemorySafe, _ kept: MemorySafe) -> Post {
    Post(
      wire: wire, keys: keys, kept: kept, links: URL(filePath: "/w"),
      now: { Date(timeIntervalSince1970: 1_800_036_000) }, pause: { _ in })
  }

  private func start(_ phone: RealPhone) async -> EraseResult? {
    await phone.open(nil) { await $0.start(at: DeleteTests.now) }
  }
  private func goOn(_ phone: RealPhone) async -> EraseResult? {
    await phone.open(nil) { await $0.goOn(at: DeleteTests.now) }
  }

  /// Everything deleted here, and told that Friends is on the other iPhone.
  private func toldElsewhere() async throws -> (RealPhone, BoxAddress) {
    let phone = RealPhone(BoxServer(), MemorySafe())
    let box = try await phone.post().openBox(deliverTo: Data([1]), after: .startFresh)
    try await phone.post().allow(WritePass(secret: "a friend's"))
    _ = try await Self.later(phone.server, phone.iCloud, MemorySafe())
      .openBox(deliverTo: nil, after: .startFresh)
    #expect(await start(phone)?.ending == .heldElsewhere)
    return (phone, box)
  }

  /// They tap "Use Friends on this iPhone", and the answer is lost. The server has moved it here, so the
  /// next launch may close it.
  @Test func aMoveHereWhoseAnswerWasLostIsNotClosed() async throws {
    let (phone, box) = try await toldElsewhere()
    let post = Self.later(LosesMoves(server: phone.server), phone.iCloud, phone.kept)
    await #expect(throws: PostError.offline) {
      _ = try await post.openBox(deliverTo: nil, after: .startFresh)
    }
    _ = await goOn(phone)
    #expect(phone.server.boxes == [box.number])
  }

  /// The same, with the app stopped at each step of the move.
  @Test func aMoveHereStoppedAnywhereIsNotClosed() async throws {
    var steps = 0
    var wasKilled = true
    while wasKilled {
      steps += 1
      let (phone, box) = try await toldElsewhere()
      phone.life.start(dyingAfter: steps)
      _ = try? await phone.post().openBox(deliverTo: nil, after: .startFresh)
      wasKilled = phone.life.isOver
      _ = await goOn(phone)
      #expect(phone.server.boxes == [box.number], "killed after \(steps)")
    }
    #expect(steps > 3)
  }

  /// Friends is on here again. Then iCloud brings what the other iPhone wrote about the box before.
  @Test func theOtherIPhonesLateWordDoesNotCloseABoxTakenBack() async throws {
    let (phone, box) = try await toldElsewhere()
    let before = phone.iCloud.read("post.box")
    phone.life.start(dyingAfter: nil)
    _ = try await phone.post().openBox(deliverTo: nil, after: .startFresh)
    phone.iCloud.write(before, to: "post.box")
    _ = await goOn(phone)
    #expect(phone.server.boxes == [box.number])
  }

  /// Told it's on the other iPhone, and asked again with iCloud Keychain off: what was known is lost.
  @Test func deletingTwiceDoesNotForgetWhatWasKnown() async throws {
    let (phone, _) = try await toldElsewhere()
    for name in phone.iCloud.names(startingWith: "") { phone.iCloud.write(nil, to: name) }
    let result = await start(phone)
    #expect(!phone.server.boxes.isEmpty)
    #expect(result?.isDone == false)
  }

  /// Held: taken back without a hitch, it's left alone and nothing more is said.
  @Test func aBoxTakenBackIsLeftAlone() async throws {
    let (phone, box) = try await toldElsewhere()
    phone.life.start(dyingAfter: nil)
    _ = try await phone.post().openBox(deliverTo: nil, after: .startFresh)
    for _ in 0..<2 { #expect(await goOn(phone) == nil) }
    #expect(phone.server.boxes == [box.number])
    #expect(try await phone.post().friendsHere() == .here)
  }

  /// Held: one box here, one on another iPhone and one without its keys, killed anywhere, twice, and
  /// each ending is told once.
  @Test func threeBoxesKilledAnywhere() async throws {
    var steps = 0
    var wasKilled = true
    while wasKilled {
      steps += 1
      let phone = RealPhone(BoxServer(), MemorySafe())
      let mine = try await phone.post().openBox(deliverTo: nil, after: .startFresh)
      let theirs = MemorySafe()
      let other = Self.later(phone.server, theirs, MemorySafe())
      let elsewhere = try await other.openBox(deliverTo: nil, after: .startFresh)
      let keys = "post.keys." + elsewhere.number
      phone.iCloud.write(theirs.read(keys), to: keys)
      phone.iCloud.write(Data("true".utf8), to: "post.friend.AAAAAAAAAAAAAAAAAAAAAA.x")
      _ = await phone.open(steps) { await $0.start(at: DeleteTests.now) }
      wasKilled = phone.life.isOver
      _ = await phone.open(1 + steps * 7 % 11) { await $0.goOn(at: DeleteTests.now) }
      var told: [Deletion?] = []
      for _ in 0..<3 {
        told.append(await goOn(phone)?.ending)
        _ = await phone.open(nil) { delete in
          delete.understood()
          return nil
        }
      }
      #expect(told == [.couldntCheck, .heldElsewhere, nil], "killed after \(steps)")
      #expect(phone.server.boxes == [elsewhere.number], "killed after \(steps)")
      #expect(!phone.server.boxes.contains(mine.number), "killed after \(steps)")
      #expect(phone.iCloud.read(keys) == theirs.read(keys), "killed after \(steps)")
    }
    #expect(steps > 5)
  }
}
