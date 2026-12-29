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
    /// It may be handed in at night, to be held. Missing in what an earlier version queued.
    var mayWait: Bool?
    /// An answer to a link.
    var isAnswer: Bool?
    var isWritten: Bool?
    /// It didn't go when it was written, so from now on it's held.
    var again: Bool?
  }
  var letters: [Letter] = []
  var failingSince: Date?
  /// The last number given to what was written to each friend.
  var written: [String: UInt64] = [:]
  /// The hour each note left, by pass, for a day.
  var left: [String: [Int]] = [:]
  /// By box number, when a held answer is given out. Nothing held for that box goes before it.
  var due: [String: Date] = [:]

  private enum CodingKeys: String, CodingKey {
    case letters, failingSince, written, left, due
  }

  init() {}

  /// One entry that can't be read costs that entry and no other.
  init(from decoder: any Decoder) throws {
    let box = try decoder.container(keyedBy: CodingKeys.self)
    letters = box.entries(.letters)
    failingSince = try? box.decodeIfPresent(Date.self, forKey: .failingSince)
    written = box.entries(.written)
    left = box.entries(.left)
    due = box.entries(.due)
  }
}

extension Post {
  static let outboxName = "post.outbox"
  static let inboxName = "post.inbox"

  /// Sends something to one friend, or keeps it to send later. After `notAfter` it's dropped
  /// instead: a goodnight is no use in the morning.
  public func send(
    _ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date
  ) async throws(PostError) -> LetterSent {
    let began = now()
    guard let id = try await write(content, to: box, pass: pass, notAfter: notAfter) else {
      return .not
    }
    let atOnce = !content.mayWait && mayGoNow
    let dropped = try await sendWaiting(to: box, atOnce: atOnce, began: began)
    if dropped.contains(id) { return .not }
    return try loadOutbox().letters.contains { $0.id == id } ? .waiting : .gone
  }

  public func queue(_ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date)
    async throws(PostError)
  {
    _ = try await write(content, to: box, pass: pass, notAfter: notAfter)
  }

  /// Puts it with what's waiting, and returns its id. Nil if friends is off.
  private func write(_ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date)
    async throws(PostError) -> Data?
  {
    guard try await use() else { return nil }
    let whole: Data
    let parts: Int
    do {
      whole = try Sealer.encode(content)
      parts = try Sealer.pieces(of: whole)
    } catch { throw .notANote }
    guard box.publicKey.count == 32 else { throw .notANote }
    let id = randomBytes(16)
    try await append(
      .init(
        id: id, order: 0, content: whole, shows: content.shows, parts: parts, box: box, pass: pass,
        notAfter: notAfter, mayWait: content.mayWait,
        isAnswer: content.isAnswer,
        isWritten: content.isWritten))
    return id
  }

  /// Sending is using friends here. False if friends is off.
  private func use() async throws(PostError) -> Bool {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard let state = try load(), try !isOff(state), try holds(state) else { return false }
    // What can't be told now is told later.
    _ = try? await tell()
    return true
  }

  private func append(_ letter: Outbox.Letter) async throws(PostError) {
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    var outbox = try loadOutbox()
    outbox.letters.append(letter)
    try save(outbox)
  }

  /// Whatever couldn't go when it was tapped, all of it held: its arrival says nothing of when this
  /// phone was opened or found the internet again.
  public func flush() async throws(PostError) {
    _ = try await sendWaiting(to: nil, atOnce: false, began: now())
  }

  public func isWaiting(to box: BoxAddress, writtenOnly: Bool) async throws(PostError) -> Bool {
    let moment = now()
    return try loadOutbox().letters.contains {
      $0.box.number == box.number && (!writtenOnly || $0.isWritten == true && $0.notAfter > moment)
    }
  }

  public func dropWaiting(to box: BoxAddress) async throws(PostError) {
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    var outbox = try loadOutbox()
    outbox.letters.removeAll { $0.box.number == box.number }
    if outbox.letters.isEmpty { outbox.failingSince = nil }
    try save(outbox)
  }

  /// Sends what's waiting, for one box that's just been tapped or, held, for all, and returns the
  /// ids it gave up on. It stops a while after it
  /// `began`: iPhone may have put the app to sleep in the middle, and going on at the next opening
  /// would be sending because the app was opened.
  private func sendWaiting(to box: BoxAddress?, atOnce: Bool, began: Date) async throws(PostError)
    -> Set<Data>
  {
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    var outbox = try loadOutbox()
    let now = now()
    var dropped = Set(outbox.letters.filter { $0.notAfter <= now }.map(\.id))
    outbox.letters.removeAll { dropped.contains($0.id) }
    try save(outbox)
    // Something written goes only when a tap is sending at once, to whoever it was for.
    let isForThem = { (letter: Outbox.Letter) in
      if letter.isWritten == true { return atOnce }
      return box.map { letter.box.number == $0.number } ?? true
    }
    // In the night only what's held may go.
    let maySend = { (letter: Outbox.Letter) in
      self.mayGoNow || letter.mayWait == true || letter.isAnswer == true
    }
    if outbox.letters.filter(isForThem).contains(where: maySend) {
      do throws(PostError) {
        try await confirmHeld(anyHour: !mayGoNow)
      } catch .offline {
        outbox.failingSince = outbox.failingSince ?? now
        try save(outbox)
        return dropped
      } catch .movedAway {
        // What this iPhone had waiting is never sent from it, even if Friends comes back.
        dropped.formUnion(outbox.letters.map(\.id))
        outbox.letters = []
        try save(outbox)
        return dropped
      } catch {
        return dropped
      }
    }
    let until = began.addingTimeInterval(Numbers.sendingSeconds)
    // Answers first: nothing written may overtake one.
    let due = outbox.letters.filter(isForThem)
    let answersFirst = due.filter { $0.isAnswer == true } + due.filter { $0.isAnswer != true }
    letters: for var letter in answersFirst {
      // One whose reader hasn't got our answer yet stays for a later tap.
      if letter.isWritten == true, letter.again == true,
        (outbox.due[letter.box.number] ?? .distantPast) > now
      {
        continue
      }
      while letter.gone < letter.parts {
        // Friends may be off, turned off on this iPhone or another, or while the last was going.
        guard let state = try load(), try !isOff(state) else {
          try forget()
          return dropped
        }
        // Another of this person's iPhones holds the box now: this one sends nothing.
        guard try holds(state), self.now() < until else { break letters }
        guard maySend(letter) else { continue letters }
        let release = release(letter, fresh: box != nil, in: outbox)
        let stamp = release?.at ?? now
        let day = Sealer.noteDay(stamp)
        // The server drops what's over its limits without a word, so it's held back here.
        let hour = Int((now.timeIntervalSince1970 + ahead) / 3600)
        let lately = (outbox.left[letter.pass.secret] ?? []).filter { $0 >= hour - 24 }
        guard lately.count < Numbers.notesADay,
          lately.filter({ $0 >= hour - 1 }).count < Numbers.notesAnHour
        else { continue letters }
        do {
          // The same bytes again while they're good, so the server knows them. A day-old seal is
          // made again, or the friend's phone would refuse what arrives.
          if letter.order == 0 {
            // Counted for each friend alone, from today's start at least, so that what another of
            // this person's iPhones writes later counts as later.
            let friend = letter.box.publicKey.urlSafe
            letter.order = max(
              (outbox.written[friend] ?? 0) + 1, UInt64(clamping: day) * 100_000)
            outbox.written[friend] = letter.order
          }
          let isStale = release == nil ? day > letter.sealedOn + 1 : day != letter.sealedOn
          if letter.sealed == nil || isStale {
            letter.sealed = try? Sealer(state.keys).piece(
              letter.gone, of: letter.content, id: letter.id, order: letter.order,
              to: letter.box.publicKey, at: stamp,
              lasting: letter.mayWait == true ? Numbers.daysHeld : Numbers.daysToLive)
            letter.sealedOn = day
            try keep(letter, in: &outbox)
          }
          guard let sealed = letter.sealed else { throw PostError.notANote }
          let note = SealedNote(bytes: sealed, shows: letter.shows && letter.gone == 0)
          try await post(
            note, in: letter.box, pass: letter.pass, until: until, release: release)
          if letter.isAnswer == true { outbox.due[letter.box.number] = release?.at }
          outbox.left[letter.pass.secret] = lately + [hour]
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
        } catch {
          dropped.insert(letter.id)
          letter.gone = letter.parts
        }
        guard try isOn() else { continue }
        try keep(letter, in: &outbox)
      }
      outbox.letters.removeAll { $0.id == letter.id && letter.gone >= letter.parts }
      try save(outbox)
    }
    if outbox.letters.isEmpty { outbox.failingSince = nil }
    for index in outbox.letters.indices { outbox.letters[index].again = true }
    outbox.due = outbox.due.filter { $0.value > now }
    // Nothing is written back once Friends is off.
    guard try isOn() else {
      try forget()
      return dropped
    }
    try save(outbox)
    return dropped
  }

  /// Nil to go at once: only what was tapped just now, by day, to be read now.
  private func release(_ letter: Outbox.Letter, fresh: Bool, in outbox: Outbox)
    -> (at: Date, wakes: Bool)?
  {
    if letter.isWritten == true { return nil }
    if fresh, letter.again != true, mayGoNow, letter.mayWait != true { return nil }
    // By the server's clock, which refuses a time too far off.
    let moment = now().addingTimeInterval(ahead)
    if letter.isAnswer == true {
      let at = Release.answer(after: moment, in: calendar()) { Int.random(in: 0..<$0) }
      return (at, true)
    }
    let after = Release.wholeHour(from: outbox.due[letter.box.number] ?? moment)
    return (max(Release.slot(after: moment, in: calendar()), after), false)
  }

  private func isOn() throws(PostError) -> Bool {
    guard let state = try load() else { return false }
    return try !isOff(state)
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
