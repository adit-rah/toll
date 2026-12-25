import Foundation
import Promises
import Sealing
import Synchronization

@testable import PostOffice

/// Several boxes, with the server's rules for passes, as post-office/src has them.
final class ManyBoxes: FakeServer {
  struct Box: Sendable {
    var version: Int
    var passes: [String]
    var notes: [Data] = []
  }
  private struct State {
    var boxes: [String: Box] = [:]
    var cancelled: [String: Set<String>] = [:]
    var closed: Set<String> = []
    var asked: [(path: String, body: String)] = []
  }
  private let state = Mutex(State())
  func box(_ number: String) -> Box? { state.withLock { $0.boxes[number] } }
  var asked: [(path: String, body: String)] { state.withLock { $0.asked } }

  private struct Said: Encodable {
    var version: Int?
    var passes: [String]?
    var cancelled: [String]?
  }
  private struct Asked: Decodable {
    var box: String
    var version: Int?
    var passes: [String]?
    var cancelled: [String]?
    var spent: [String: Int]?
    var have: [String]?
    var pass: String?
    var note: Data?
  }
  private struct Notes: Encodable {
    var notes: [Data]
    var passes: [String]
    var version: Int
  }

  func answers(_ path: String, body: Data, signature: String?) async throws -> Answer {
    let asked = try JSONDecoder().decode(Asked.self, from: body)
    let yes = Answer(status: 204, body: Data())
    return try state.withLock { state in
      state.asked.append((path, String(decoding: body, as: UTF8.self)))
      switch path {
      case "/leave":
        if let pass = asked.pass, let note = asked.note,
          state.boxes[asked.box]?.passes.contains(Digest.of(pass)) == true
        {
          state.boxes[asked.box]?.notes.append(note)
        }
        return yes
      case "/collect":
        guard var box = state.boxes[asked.box] else {
          return Answer(status: 404, body: Data(#"{"error":"boxGone"}"#.utf8))
        }
        box.notes.removeAll { asked.have?.contains(Digest.of($0)) == true }
        state.boxes[asked.box] = box
        let said = Notes(notes: box.notes, passes: box.passes, version: box.version)
        return Answer(status: 200, body: try JSONEncoder().encode(said))
      case "/close":
        state.boxes[asked.box] = nil
        state.closed.insert(asked.box)
        return yes
      default: break
      }
      if state.closed.contains(asked.box) {
        return Answer(status: 410, body: Data(#"{"error":"closed"}"#.utf8))
      }
      guard let version = asked.version, let passes = asked.passes, passes.count <= 40 else {
        return Answer(status: 400, body: Data())
      }
      let dead = state.cancelled[asked.box, default: []].union(asked.cancelled ?? [])
        .union((asked.spent ?? [:]).keys)
      state.cancelled[asked.box] = dead
      state.boxes[asked.box]?.passes.removeAll { dead.contains($0) }
      let named = passes.filter { dead.contains($0) }
      var said = Said(cancelled: named.isEmpty ? nil : named)
      if let box = state.boxes[asked.box], box.version != version {
        said.version = box.version
        said.passes = box.passes
        return Answer(status: 409, body: try JSONEncoder().encode(said))
      }
      let notes = state.boxes[asked.box]?.notes ?? []
      state.boxes[asked.box] = Box(
        version: version + 1, passes: passes.filter { !dead.contains($0) }, notes: notes)
      return named.isEmpty ? yes : Answer(status: 200, body: try JSONEncoder().encode(said))
    }
  }
}
