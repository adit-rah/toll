import Foundation
import Promises
import Sealing

struct Outbox: Codable, Sendable {
  struct Letter: Codable, Sendable {
    var id: String
    var notes: [SealedNote]
    var box: BoxAddress
    var pass: WritePass
    var notAfter: Date
  }
  var letters: [Letter] = []
  var failingSince: Date?
}

extension Post {
  static let outboxName = "post.outbox"
  static let inboxName = "post.inbox"

  /// Seals something for one friend and sends it, or keeps it to send later. After `notAfter` it's
  /// dropped instead: a goodnight is no use in the morning.
  public func send(
    _ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date
  ) async throws(PostError) -> LetterSent {
    guard let state = try load(), !state.closing else { return .not }
    let notes: [SealedNote]
    do { notes = try Sealer(state.keys).seal(content, to: box.publicKey, at: now()) } catch {
      throw .notANote
    }
    let id = randomBytes(16).urlSafe
    try await queue(.init(id: id, notes: notes, box: box, pass: pass, notAfter: notAfter))
    let dropped = try await sendWaiting()
    if dropped.contains(id) { return .not }
    return try loadOutbox().letters.contains { $0.id == id } ? .waiting : .gone
  }

  private func queue(_ letter: Outbox.Letter) async throws(PostError) {
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    var outbox = try loadOutbox()
    outbox.letters.append(letter)
    try save(outbox)
  }

  public func flush() async throws(PostError) { _ = try await sendWaiting() }

  /// Sends what's waiting, and returns the ids it gave up on.
  private func sendWaiting() async throws(PostError) -> Set<String> {
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    var outbox = try loadOutbox()
    let now = now()
    var dropped = Set(outbox.letters.filter { $0.notAfter <= now }.map(\.id))
    outbox.letters.removeAll { dropped.contains($0.id) }
    try save(outbox)
    guard mayGoNow else { return dropped }
    letters: for letter in outbox.letters {
      var letter = letter
      while let note = letter.notes.first {
        do {
          try await leave(note, in: letter.box, pass: letter.pass)
          letter.notes.removeFirst()
          outbox.failingSince = nil
        } catch .offline {
          outbox.failingSince = outbox.failingSince ?? now
          break letters
        } catch .notNow {
          // Midnight passed on the way. That isn't the server being down.
          break letters
        } catch .tooMany {
          // Tomorrow, if it's still worth sending then.
          continue letters
        } catch {
          dropped.insert(letter.id)
          letter.notes = []
        }
        // Friends may have been switched off while this was on its way.
        guard try load()?.closing == false else { return dropped }
        if let at = outbox.letters.firstIndex(where: { $0.id == letter.id }) {
          outbox.letters[at] = letter
        }
        try save(outbox)
      }
      outbox.letters.removeAll { $0.id == letter.id && letter.notes.isEmpty }
      try save(outbox)
    }
    if outbox.letters.isEmpty { outbox.failingSince = nil }
    try save(outbox)
    return dropped
  }

  func loadInbox() throws(PostError) -> Inbox {
    do { return try kept.load(Inbox.self, Self.inboxName) ?? Inbox() } catch { throw .offline }
  }

  func save(_ inbox: Inbox) throws(PostError) {
    do { try kept.save(inbox, Self.inboxName) } catch { throw .offline }
  }

  func loadOutbox() throws(PostError) -> Outbox {
    do { return try kept.load(Outbox.self, Self.outboxName) ?? Outbox() } catch { throw .offline }
  }

  func save(_ outbox: Outbox) throws(PostError) {
    do { try kept.save(outbox, Self.outboxName) } catch { throw .offline }
  }

  func forget() throws(PostError) {
    do {
      try kept.write(nil, to: Self.outboxName)
      try kept.write(nil, to: Self.inboxName)
    } catch { throw .offline }
  }
}
