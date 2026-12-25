import Foundation
import Promises
import Sealing

/// What `send` did with a note.
public enum Sent: Sendable, Equatable {
  case gone
  /// It's kept, and goes when it may and the server can be reached.
  case waiting
  /// It can't go: the friend's box is closed, the pass is cancelled, or its time passed.
  case not
}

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

  /// Whether a note may leave this phone now. In the small hours nothing does: a note arriving then
  /// would say its sender was up.
  public static func mayGo(at now: Date, in calendar: Calendar) -> Bool {
    let hour = calendar.component(.hour, from: now)
    return !(Numbers.quietFrom..<Numbers.quietUntil).contains(hour)
  }

  /// Seals something for one friend and sends it, or keeps it to send later. After `notAfter` it's
  /// dropped instead: a goodnight is no use in the morning.
  public func send(
    _ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date, at now: Date,
    in calendar: Calendar
  ) async throws(PostError) -> Sent {
    guard let state = try load(), !state.closing else { return .not }
    let notes: [SealedNote]
    do { notes = try Sealer(state.keys).seal(content, to: box.publicKey, at: now) } catch {
      throw .notANote
    }
    let id = randomBytes(16).urlSafe
    try await queue(.init(id: id, notes: notes, box: box, pass: pass, notAfter: notAfter))
    let dropped = try await flush(at: now, in: calendar)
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

  /// Sends what's waiting. Called when the app is opened or woken. Returns the ids it gave up on.
  @discardableResult
  public func flush(at now: Date, in calendar: Calendar) async throws(PostError) -> Set<String> {
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    var outbox = try loadOutbox()
    var dropped = Set(outbox.letters.filter { $0.notAfter <= now }.map(\.id))
    outbox.letters.removeAll { dropped.contains($0.id) }
    try save(outbox)
    guard Self.mayGo(at: now, in: calendar) else { return dropped }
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

  /// Since when the server couldn't be reached with a note waiting.
  public func failingSince() throws(PostError) -> Date? { try loadOutbox().failingSince }

  /// For the extension that opens the note a notification carries. It only looks: the note is still
  /// waiting at the server, and `read` takes it. Nil leaves the notification's own words, and so does a
  /// gift, which comes in pieces.
  public func peek(_ note: Data, friends: Set<Data>, at now: Date) throws(PostError) -> Received? {
    guard let state = try load(), !state.closing else { return nil }
    var inbox = try loadInbox()
    let opened = try? Sealer(state.keys).open(SealedNote(bytes: note, shows: true))
    return opened.flatMap { inbox.take($0, friends: friends, at: now) }
  }

  /// Collects and opens what's waiting, and keeps only what's to be believed. `friends` are their
  /// public keys.
  public func read(friends: Set<Data>, at now: Date) async throws(PostError) -> [Received] {
    // Looked at first: the server erases what it hands over, so nothing is collected that couldn't
    // be recorded.
    _ = try loadInbox()
    let notes = try await collect()
    guard !notes.isEmpty, let state = try load(), !state.closing else { return [] }
    let sealer = Sealer(state.keys)
    var inbox = try loadInbox()
    let received = notes.compactMap { note in
      (try? sealer.open(note)).flatMap { inbox.take($0, friends: friends, at: now) }
    }
    do { try kept.save(inbox, Self.inboxName) } catch { throw .offline }
    return received
  }

  private func loadInbox() throws(PostError) -> Inbox {
    do { return try kept.load(Inbox.self, Self.inboxName) ?? Inbox() } catch { throw .offline }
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
