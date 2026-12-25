import Foundation
import Promises
import Sealing

extension Post {
  /// For the extension that opens the note a notification carries. No name comes with it: the
  /// extension writes the one saved on this phone for that sender's key, or "Friend" if there's none or
  /// it can't be read. It only looks: the note is still
  /// waiting at the server, and `read` takes it. Nil leaves the notification's own words, and so does a
  /// gift, which comes in pieces.
  public func peek(_ note: Data, friends: Set<Data>) throws(PostError) -> Received? {
    guard let state = try load(), !state.closing else { return nil }
    var inbox = try loadInbox()
    let opened = try? Sealer(state.keys).open(SealedNote(bytes: note, shows: true))
    let invited = Set(state.invitations.keys)
    return opened.flatMap { inbox.take($0, friends: friends, invited: invited, at: now()) }
  }

  /// Each batch is saved here before the server is told to erase it, so a note survives a lost answer
  /// or the app being stopped between any two steps.
  public func read(friends: Set<Data>) async throws(PostError) -> [Received] {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard let state = try load() else { return [] }
    if state.closing {
      try await finishClosing()
      return []
    }
    var inbox = try loadInbox()
    guard try holds(state) else { return inbox.unread }
    do {
      try await tell()
      // Read again: telling may have learned of a link that's cancelled.
      let cancelled = try cancelled().all
      let invited = Set(
        (try load()?.invitations ?? [:]).filter { !cancelled.contains($0.value) }.keys)
      let sealer = Sealer(state.keys)
      for _ in 0..<Numbers.mostBatches {
        let (notes, more) = try await fetch(have: inbox.toErase)
        inbox.toErase = []
        for note in notes {
          let hash = Digest.of(note)
          if let opened = try? sealer.open(SealedNote(bytes: note, shows: false)) {
            inbox.take(opened, friends: friends, invited: invited, hash: hash, at: now())
          } else {
            inbox.toErase.append(hash)
          }
        }
        // Pieces still waiting for the rest stay at the server, unless they're in the way of more.
        if inbox.toErase.isEmpty, more { inbox.toErase = notes.map { Digest.of($0) } }
        try save(inbox)
        if inbox.toErase.isEmpty { break }
      }
    } catch {
      // What was saved before is still handed over, and in the night that's all there is.
      let saved = try loadInbox().unread
      if saved.isEmpty, error != .notNow { throw error }
      return saved
    }
    return inbox.unread
  }

  public func done(_ ids: Set<String>) async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    var inbox = try loadInbox()
    inbox.done(ids)
    try save(inbox)
  }

  /// Since when the server couldn't be reached with a note waiting.
  public func failingSince() throws(PostError) -> Date? { try loadOutbox().failingSince }

  public nonisolated func link(for invitation: Invitation) -> URL? {
    try? invitation.link(from: links)
  }

  public nonisolated func invitation(from link: URL) -> Invitation? { Invitation(link: link) }
}
