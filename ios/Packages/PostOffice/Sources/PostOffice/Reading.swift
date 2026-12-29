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
    guard let state = try load(), try !isOff(state), try holds(state) else { return nil }
    var inbox = try loadInbox()
    let opened = try? Sealer(state.keys).open(SealedNote(bytes: note, shows: true))
    guard let opened else { return nil }
    let invited = try invited(state, sent: opened.runsOut - Numbers.daysToLive)
    return inbox.take(opened, friends: friends, invited: invited, at: now())
  }

  /// Each batch is saved here before anything is told to the server, so a note survives a lost answer
  /// or the app being stopped between any two steps.
  public func read(friends: Set<Data>) async throws(PostError) -> [Received] {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard let state = try load() else { return [] }
    if try isOff(state) {
      // From an iPhone that no longer holds it, the one that does will close it.
      do throws(PostError) { try await finishClosing() } catch .movedAway {}
      return []
    }
    // Held elsewhere: nothing here is handed over as if it were new.
    guard try holds(state) else { return [] }
    do {
      // What can't be told is no reason to leave notes waiting.
      var told = false
      do { told = try await tell() } catch {}
      for turn in 0..<Numbers.mostBatches {
        var inbox = try loadInbox()
        // More than one request holds: the rest are handed over again, and told then.
        let have = Array(inbox.toErase.prefix(Numbers.notesAtOnce))
        guard let batch = try await fetch(have: have) else { break }
        if turn == 0 {
          do {
            if let there = batch.there {
              _ = try await learn(there)
            } else if !told {
              _ = try await tell(anyway: true)
            }
          } catch {}
        }
        // Read again: telling may have learned of a removal.
        guard let state = try load(), try !isOff(state) else { return [] }
        let sealer = Sealer(state.keys)
        let links = Set(try links(state).keys)
        inbox.toErase = []
        for note in batch.notes {
          let hash = Digest.of(note)
          let opened: Opened
          do throws(SealingError) {
            opened = try sealer.open(SealedNote(bytes: note, shows: false))
          } catch {
            if Sealer.isLater(note) { inbox.keep(shut: note, at: now()) }
            inbox.toErase.append(hash)
            continue
          }
          let invited = try invited(state, sent: opened.runsOut - Numbers.daysToLive)
          inbox.take(
            opened, friends: friends, invited: invited, links: links, hash: hash, at: now())
        }
        // Pieces still waiting for the rest stay at the server, unless they're in the way of more.
        if inbox.toErase.isEmpty, batch.more { inbox.toErase = batch.notes.map { Digest.of($0) } }
        try save(inbox)
        if inbox.toErase.isEmpty { break }
      }
      try await closeOlder()
    } catch PostError.movedAway {
      return []
    } catch {
      // What was saved before is still handed over, and in the night that's all there is.
      let saved = try unread(state, friends)
      if saved.isEmpty, error != .notNow { throw error }
      return saved
    }
    return try unread(state, friends)
  }

  /// What's saved and not `done`, without what was kept from someone since removed.
  private func unread(_ state: BoxState, _ friends: Set<Data>) throws(PostError) -> [Received] {
    var inbox = try loadInbox()
    let before = inbox
    try reread(&inbox, state, friends)
    inbox.drop(allBut: friends, voided: try voided(state))
    if inbox != before { try save(inbox) }
    return inbox.unread
  }

  /// What an earlier version of the app couldn't read, looked at again.
  private func reread(_ inbox: inout Inbox, _ state: BoxState, _ friends: Set<Data>)
    throws(PostError)
  {
    try inbox.revisit(
      Sealer(state.keys), friends: friends, at: now(),
      invited: { (day) throws(PostError) in try invited(state, sent: day) })
  }

  public func done(_ ids: Set<String>) async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    var inbox = try loadInbox()
    inbox.done(ids)
    try save(inbox)
    // Told at once, so that a move doesn't hand a finished note to the next iPhone. If it can't be,
    // the next read tells it.
    do {
      guard !inbox.toErase.isEmpty, let state = try load(), try !isOff(state), try holds(state)
      else { return }
      let have = Array(inbox.toErase.prefix(Numbers.notesAtOnce))
      guard try await fetch(have: have) != nil else { return }
      inbox.toErase.removeFirst(have.count)
      try save(inbox)
    } catch {}
  }

  /// Since when the server couldn't be reached with a note waiting.
  public func failingSince() throws(PostError) -> Date? {
    let outbox = try loadOutbox()
    // One that's too old to go is no longer waiting.
    let now = now()
    return outbox.letters.contains { $0.notAfter > now } ? outbox.failingSince : nil
  }

  public nonisolated func link(for invitation: Invitation) -> URL? {
    try? invitation.link(from: links)
  }

  public nonisolated func invitation(from link: URL) -> Invitation? { Invitation(link: link) }
}
