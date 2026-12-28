import Foundation
import PostOffice
import Sealing
import Synchronization

/// The server as a phone meets it: boxes, who holds them, who may write and what waits. It answers in
/// the server's own words.
final class MadeUpOffice: Wire {
  struct Offline: Error {}
  fileprivate struct Box {
    var holder: String
    var passes: [String] = []
    var version = 0
    var notes: [String] = []
    /// Held notes, each with the time it was handed in.
    var held: [(note: String, since: Double)] = []
  }
  fileprivate struct State {
    var isOnline = true
    var boxes: [String: Box] = [:]
    var closed: Set<String> = []
    var cancelled: [String: Set<String>] = [:]
    var sent: Set<String> = []
    /// The last time any phone stamped. A note left has no stamp of its own.
    var heard = 0.0
    var asked: [String] = []
    /// Requests to these paths go nowhere until they're let through.
    var stuck: Set<String> = []
    var waiting: [CheckedContinuation<Void, Never>] = []
  }
  private let state = Mutex(State())

  var asked: [String] { state.withLock { $0.asked } }
  var boxes: Int { state.withLock { $0.boxes.count } }
  var notes: Int { state.withLock { $0.boxes.values.map(\.notes.count).reduce(0, +) } }
  var isHoldingSomeone: Bool { state.withLock { !$0.waiting.isEmpty } }
  func connect(_ isOnline: Bool) { state.withLock { $0.isOnline = isOnline } }
  func hold(_ paths: Set<String>) { state.withLock { $0.stuck = paths } }
  func letThrough() {
    let waiting = state.withLock { state in
      defer { (state.stuck, state.waiting) = ([], []) }
      return state.waiting
    }
    for one in waiting { one.resume() }
  }

  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    await withCheckedContinuation { (go: CheckedContinuation<Void, Never>) in
      let isFree = state.withLock { state in
        state.asked.append(path)
        guard state.stuck.contains(path) else { return true }
        state.waiting.append(go)
        return false
      }
      if isFree { go.resume() }
    }
    guard let fields = try JSONSerialization.jsonObject(with: body) as? [String: Any],
      let number = fields["box"] as? String
    else { return Answer(status: 400, body: Data()) }
    let (status, word, more): (Int, String, [String: any Sendable]) = try state.withLock { state in
      guard state.isOnline else { throw Offline() }
      if let stamp = fields["stamp"] as? Int { state.heard = Double(stamp) }
      if path == "/leave" {
        state.leave(fields, in: number)
        return (200, "ok", [:])
      }
      let holder = fields["holder"] as? String ?? ""
      let isMoving = fields["take"] as? Bool == true
      if let box = state.boxes[number], box.holder != holder, !isMoving {
        return (409, "moved", [:])
      }
      if path == "/close" {
        state.boxes[number] = nil
        state.closed.insert(number)
        return (200, "closed", [:])
      }
      if state.closed.contains(number) { return (410, "closed", [:]) }
      return path == "/open"
        ? state.open(fields, number, holder, isMoving) : state.collect(fields, number)
    }
    let all = more.merging(["box": number, "word": word]) { first, _ in first }
    return Answer(status: status, body: try JSONSerialization.data(withJSONObject: all))
  }
}

extension MadeUpOffice.State {
  /// The answer is the same whether it's kept or not.
  fileprivate mutating func leave(_ fields: [String: Any], in number: String) {
    guard let pass = fields["pass"] as? String, let note = fields["note"] as? String,
      boxes[number]?.passes.contains(Digest.of(pass)) == true, sent.insert(note).inserted
    else { return }
    guard fields["held"] as? Bool == true else {
      boxes[number]?.notes.append(note)
      return
    }
    boxes[number]?.held.append((note, heard))
  }

  /// As the server does: given out from the next noon or 6 pm.
  private func isDue(since: Double, at now: Double) -> Bool {
    let slots = [12, 18].compactMap {
      Calendar.autoupdatingCurrent.nextDate(
        after: Date(timeIntervalSince1970: since),
        matching: DateComponents(hour: $0, minute: 0, second: 0), matchingPolicy: .nextTime)
    }
    return (slots.min()?.timeIntervalSince1970 ?? since) <= now
  }

  fileprivate mutating func open(
    _ fields: [String: Any], _ number: String, _ holder: String, _ isMoving: Bool
  ) -> (Int, String, [String: any Sendable]) {
    cancelled[number, default: []].formUnion(fields["cancelled"] as? [String] ?? [])
    cancelled[number, default: []].formUnion((fields["spent"] as? [String: Int] ?? [:]).keys)
    let gone = cancelled[number] ?? []
    var box = boxes[number] ?? MadeUpOffice.Box(holder: holder)
    box.holder = holder
    let version = fields["version"] as? Int ?? 0
    if boxes[number] != nil, !isMoving, version != box.version {
      return (
        409, "changed",
        ["version": box.version, "passes": box.passes, "cancelled": Array(gone)]
      )
    }
    if !isMoving {
      box.passes = (fields["passes"] as? [String] ?? []).filter { !gone.contains($0) }
      box.version = version + 1
    }
    boxes[number] = box
    return (
      200, "ok", ["version": box.version, "passes": box.passes, "cancelled": Array(gone)]
    )
  }

  fileprivate mutating func collect(_ fields: [String: Any], _ number: String)
    -> (Int, String, [String: any Sendable])
  {
    guard var box = boxes[number] else { return (404, "gone", [:]) }
    let now = Double(fields["stamp"] as? Int ?? 0)
    box.notes += box.held.filter { isDue(since: $0.since, at: now) }.map(\.note)
    box.held.removeAll { isDue(since: $0.since, at: now) }
    let have = Set(fields["have"] as? [String] ?? [])
    box.notes.removeAll { note in
      Data(base64Encoded: note).map { have.contains(Digest.of($0)) } ?? true
    }
    boxes[number] = box
    return (
      200, "ok",
      ["notes": box.notes, "more": false, "passes": box.passes, "version": box.version]
    )
  }
}
