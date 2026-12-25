import Foundation
import Promises
import Sealing

struct Outbox: Codable, Sendable {
  /// What's waiting is kept as written, and sealed only as it leaves: a seal carries the day.
  struct Letter: Codable, Sendable {
    var id: Data
    var order: UInt64
    var content: Data
    var shows: Bool
    var parts: Int
    var box: BoxAddress
    var pass: WritePass
    var notAfter: Date
    /// Pieces gone, and the next one as last sealed, so a second try sends the very same bytes.
    var gone = 0
    var sealed: Data?
    var sealedOn = 0
  }
  var letters: [Letter] = []
  var failingSince: Date?
  var written: UInt64 = 0
}

extension Post {
  static let outboxName = "post.outbox"
  static let inboxName = "post.inbox"

  /// Sends something to one friend, or keeps it to send later. After `notAfter` it's dropped
  /// instead: a goodnight is no use in the morning.
  public func send(
    _ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date
  ) async throws(PostError) -> LetterSent {
    guard let state = try load(), !state.closing else { return .not }
    let whole: Data
    let parts: Int
    do {
      whole = try Sealer.encode(content)
      parts = try Sealer.pieces(of: whole)
    } catch { throw .notANote }
    guard box.publicKey.count == 32 else { throw .notANote }
    let id = randomBytes(16)
    try await queue(
      .init(
        id: id, order: 0, content: whole, shows: content.shows, parts: parts, box: box, pass: pass,
        notAfter: notAfter))
    let dropped = try await sendWaiting()
    if dropped.contains(id) { return .not }
    return try loadOutbox().letters.contains { $0.id == id } ? .waiting : .gone
  }

  private func queue(_ letter: Outbox.Letter) async throws(PostError) {
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    var outbox = try loadOutbox()
    // Starts high on a new phone, so what it writes still counts as later than what the old one did.
    outbox.written = outbox.written == 0 ? UInt64(clamping: today) * 100_000 : outbox.written + 1
    var letter = letter
    letter.order = outbox.written
    outbox.letters.append(letter)
    try save(outbox)
  }

  public func flush() async throws(PostError) { _ = try await sendWaiting() }

  /// Sends what's waiting, and returns the ids it gave up on.
  private func sendWaiting() async throws(PostError) -> Set<Data> {
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    var outbox = try loadOutbox()
    let now = now()
    var dropped = Set(outbox.letters.filter { $0.notAfter <= now }.map(\.id))
    outbox.letters.removeAll { dropped.contains($0.id) }
    try save(outbox)
    letters: for var letter in outbox.letters {
      while letter.gone < letter.parts {
        // Friends may be off, turned off on this iPhone or another, or while the last was going.
        guard let state = try load(), !state.closing else {
          try forget()
          return dropped
        }
        guard mayGoNow else { break letters }
        do {
          // The same bytes again while they're good, so the server knows them. A day-old seal is
          // made again, or the friend's phone would refuse what arrives.
          if letter.sealed == nil || today > letter.sealedOn + 1 {
            letter.sealed = try? Sealer(state.keys).piece(
              letter.gone, of: letter.content, id: letter.id, order: letter.order,
              to: letter.box.publicKey, at: now)
            letter.sealedOn = today
            try keep(letter, in: &outbox)
          }
          guard let sealed = letter.sealed else { throw PostError.notANote }
          let note = SealedNote(bytes: sealed, shows: letter.shows && letter.gone == 0)
          try await post(note, in: letter.box, pass: letter.pass, fromOutbox: true)
          letter.gone += 1
          letter.sealed = nil
          outbox.failingSince = nil
        } catch PostError.offline {
          outbox.failingSince = outbox.failingSince ?? now
          break letters
        } catch PostError.notNow {
          // Midnight passed on the way. That isn't the server being down.
          break letters
        } catch PostError.notSaved {
          break letters
        } catch PostError.tooMany {
          // Tomorrow, if it's still worth sending then.
          continue letters
        } catch {
          dropped.insert(letter.id)
          letter.gone = letter.parts
        }
        guard try load()?.closing == false else { continue }
        try keep(letter, in: &outbox)
      }
      outbox.letters.removeAll { $0.id == letter.id && letter.gone >= letter.parts }
      try save(outbox)
    }
    if outbox.letters.isEmpty { outbox.failingSince = nil }
    // Nothing is written back once Friends is off.
    guard try load()?.closing == false else {
      try forget()
      return dropped
    }
    try save(outbox)
    return dropped
  }

  private func keep(_ letter: Outbox.Letter, in outbox: inout Outbox) throws(PostError) {
    if let at = outbox.letters.firstIndex(where: { $0.id == letter.id }) {
      outbox.letters[at] = letter
    }
    try save(outbox)
  }

  func loadInbox() throws(PostError) -> Inbox {
    do { return try kept.load(Inbox.self, Self.inboxName) ?? Inbox() } catch { throw .offline }
  }

  func save(_ inbox: Inbox) throws(PostError) {
    do { try kept.save(inbox, Self.inboxName) } catch { throw .notSaved }
  }

  func loadOutbox() throws(PostError) -> Outbox {
    do { return try kept.load(Outbox.self, Self.outboxName) ?? Outbox() } catch { throw .offline }
  }

  func save(_ outbox: Outbox) throws(PostError) {
    do { try kept.save(outbox, Self.outboxName) } catch { throw .notSaved }
  }

  func forget() throws(PostError) {
    do {
      try kept.write(nil, to: Self.outboxName)
      try kept.write(nil, to: Self.inboxName)
    } catch { throw .notSaved }
  }
}
