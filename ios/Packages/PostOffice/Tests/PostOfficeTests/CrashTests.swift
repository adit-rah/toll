import Foundation
import Promises
import Sealing
import Synchronization
import Testing

@testable import PostOffice

/// The app being stopped: from the chosen step on, nothing is sent, heard or written.
final class Power: Sendable {
  private let state = Mutex((left: Int.max, steps: 0))
  struct Cut: Error {}

  func cut(after steps: Int) { state.withLock { $0 = (steps, 0) } }
  func restore() { state.withLock { $0.left = .max } }
  var steps: Int { state.withLock { $0.steps } }

  func step() throws {
    try state.withLock { state in
      guard state.left > 0 else { throw Cut() }
      state.left -= 1
      state.steps += 1
    }
  }
}

/// The server's four calls in memory, as far as one phone's collecting goes.
private final class FakeOffice: FakeServer {
  private let waiting = Mutex<[Data]>([])
  let atOnce: Int
  let power: Power
  init(atOnce: Int, power: Power) {
    self.atOnce = atOnce
    self.power = power
  }

  var left: Int { waiting.withLock { $0.count } }
  func put(_ note: SealedNote) { waiting.withLock { $0.append(note.bytes) } }

  func answers(_ path: String, body: Data, signature: String?) async throws -> Answer {
    try power.step()  // lost on the way there
    var answer = Answer(status: 204, body: Data())
    if path == "/collect" {
      struct Asked: Decodable { let have: [String] }
      let have = Set(try JSONDecoder().decode(Asked.self, from: body).have)
      let (notes, more) = waiting.withLock { waiting in
        waiting.removeAll { have.contains(Digest.of($0)) }
        return (Array(waiting.prefix(atOnce)), waiting.count > atOnce)
      }
      let strings = notes.map { $0.base64EncodedString() }
      struct Said: Encodable {
        let notes: [String]
        let more: Bool
      }
      answer = Answer(status: 200, body: try JSONEncoder().encode(Said(notes: strings, more: more)))
    }
    try power.step()  // done there, lost on the way back
    return answer
  }
}

struct FragileSafe: Safe {
  let inside = MemorySafe()
  let power: Power
  func read(_ name: String) throws -> Data? { inside.read(name) }
  func names(startingWith prefix: String) throws -> [String] {
    inside.names(startingWith: prefix)
  }
  func write(_ data: Data?, to name: String) throws {
    try power.step()
    inside.write(data, to: name)
  }
}

/// A gift in pieces among other notes, batches of two so the pieces are collected apart, and the app
/// stopped before every step in turn: before and after each request, at each save here, and while the
/// friends part saves what it was given.
@Test func noNoteIsLostWhereverTheAppIsStopped() async throws {
  let sam = PhoneKeys()
  let night = Night(year: 2027, month: 1, day: 15)
  let gift = NoteContent.gift(
    WindowID(rawValue: "w"), receipt: Data(repeating: 3, count: 3000), again: false)
  let contents: [NoteContent] = [
    .said(.goodnight, night: night), gift, .takeDown, .timeZone("Europe/Paris"),
  ]

  for stopAt in 0..<200 {
    let power = Power()
    let office = FakeOffice(atOnce: 2, power: power)
    let keys = FragileSafe(power: power)
    let kept = FragileSafe(power: power)
    func start() -> Post {
      Post(
        wire: office, keys: keys, kept: kept, links: links, now: { noon }, calendar: { toronto },
        pause: { _ in })
    }
    var post = start()
    let address = try await post.openBox(deliverTo: nil)
    let friends: Set<Data> = [try sam.publicKey()]
    for content in contents {
      for note in try Sealer(sam).seal(content, to: address.publicKey, at: noon) {
        office.put(note)
      }
    }
    #expect(office.left > 6)

    // What the friends part has saved, by id.
    var saved: [String: NoteContent] = [:]
    power.cut(after: stopAt)
    var stopped = false
    do {
      for received in try await post.read(friends: friends) {
        try power.step()
        saved[received.id] = received.content
        try await post.done([received.id])
      }
    } catch { stopped = true }
    stopped = stopped || power.steps == stopAt

    power.restore()
    post = start()
    for _ in 0..<2 {
      for received in try await post.read(friends: friends) {
        saved[received.id] = received.content
        try await post.done([received.id])
      }
    }
    #expect(saved.count == contents.count, "stopped at \(stopAt)")
    #expect(
      contents.allSatisfy { content in saved.values.contains(content) }, "stopped at \(stopAt)")
    #expect(try await post.read(friends: friends).isEmpty)
    #expect(office.left == 0)
    // Every step has been tried once the whole of it runs without being stopped.
    if !stopped { return }
  }
  Issue.record("never ran to the end")
}
