import Foundation
import Promises

/// What has arrived on this phone, saved in one piece: notes the friends part hasn't taken yet, what's
/// been seen so no note is taken twice, the pieces of one still arriving, and what the server can be
/// told to erase. A note stays at the server until it's `done`, so that if Friends moves to another
/// iPhone first, that one gets it.
public struct Inbox: Codable, Sendable, Equatable {
  private var seen: [String: Int] = [:]
  private var pieces: [String: Pieces] = [:]
  private var held: [Held] = []
  /// Which sender answered each invitation: a link is answered once.
  private var answered: [String: Data] = [:]
  /// Hashes of the notes dealt with that the server may still have.
  public var toErase: [String] = []

  private struct Pieces: Codable, Sendable, Equatable {
    var runsOut: Int
    var parts: Int
    var have: [Int: Data] = [:]
    /// The pieces' own hashes, told to the server only once the whole is saved.
    var hashes: Set<String> = []
  }

  private struct Held: Codable, Sendable, Equatable {
    var note: Received
    var until: Int
    /// How the server names it, to be told once it's done with. None for one saved before this was
    /// kept, which the server has been told already.
    var hashes: Set<String>?
  }

  public init() {}

  /// Read and not yet `done`, oldest first.
  public var unread: [Received] { held.map(\.note) }

  public mutating func done(_ ids: Set<String>) {
    let finished = held.filter { ids.contains($0.note.id) }
    toErase += finished.flatMap { $0.hashes ?? [] }
    held.removeAll { ids.contains($0.note.id) }
  }

  private func unknownAnswer(in data: Data, links: Set<String>) -> Bool {
    guard let content = try? JSONDecoder().decode(NoteContent.self, from: data),
      case .hello(let hello) = content, let secret = hello.answering
    else { return false }
    return !links.contains(secret)
  }

  /// Forgets what's held from anyone who isn't a friend and hasn't a hello here that could make them
  /// one. `voided` are the links ended by a removal.
  public mutating func drop(allBut friends: Set<Data>, voided: Set<String>) {
    let welcome = Set(
      held.compactMap { held -> Data? in
        guard case .hello(let hello) = held.note.content,
          !voided.contains(hello.answering ?? "")
        else { return nil }
        return held.note.sender
      })
    let unwanted = held.filter {
      !friends.contains($0.note.sender) && !welcome.contains($0.note.sender)
    }
    toErase += unwanted.flatMap { $0.hashes ?? [] }
    held.removeAll { !friends.contains($0.note.sender) && !welcome.contains($0.note.sender) }
  }

  /// `friends` are the public keys of friends, and `invited` the secrets of links waiting for an
  /// answer. Anyone else is heard only when their hello carries one of those, and what they send after
  /// it is kept too: the friends part may not have taken the hello in yet. `hash` names the note as
  /// the server does, and lands in `toErase` unless it's a piece of something not yet whole, or a note
  /// that's now waiting to be `done`.
  @discardableResult
  public mutating func take(
    _ note: Opened, friends: Set<Data>, invited: Set<String> = [], links: Set<String>? = nil,
    hash: String? = nil, at now: Date
  ) -> Received? {
    var erase = hash.map { [$0] } ?? []
    defer { toErase += erase }
    let today = Sealer.day(now)
    pieces = pieces.filter { $0.value.runsOut >= today }
    held.removeAll { $0.until < today }
    // A day past the usual life allows for a sender whose clock is ahead.
    guard note.runsOut >= today, note.runsOut <= today + Numbers.daysToLive + 1 else { return nil }
    let name = (note.sender + note.id).urlSafe
    guard seen[name] == nil else {
      // Handed over again while it waits to be done: it stays where it is.
      if held.contains(where: { $0.note.id == name }) { erase = [] }
      return nil
    }
    let known =
      friends.contains(note.sender)
      || held.contains {
        if case .hello = $0.note.content { $0.note.sender == note.sender } else { false }
      }
    var whole = note.data
    if note.parts > 1 {
      guard known else { return nil }
      var got = pieces[name] ?? Pieces(runsOut: note.runsOut, parts: note.parts)
      got.have[note.part] = note.data
      if let hash { got.hashes.insert(hash) }
      pieces[name] = got
      guard got.have.count == got.parts else {
        erase = []
        return nil
      }
      erase = Array(got.hashes)
      whole = (0..<got.parts).reduce(into: Data()) { $0.append(got.have[$1] ?? Data()) }
      pieces[name] = nil
    }
    // An answer to a link this phone hasn't heard of may be ahead of the link, which iCloud is still
    // bringing: left at the server, to be looked at again.
    if let links, !known, unknownAnswer(in: whole, links: links) {
      erase = []
      return nil
    }
    seen[name] = note.runsOut
    if seen.count > Numbers.mostSeen, let oldest = seen.min(by: { $0.value < $1.value }) {
      seen[oldest.key] = nil
    }
    guard let content = try? JSONDecoder().decode(NoteContent.self, from: whole), content.isPlain
    else { return nil }
    if case .hello(let hello) = content {
      // The key a hello asks to be written back to has to be the one that sealed it.
      guard hello.box.publicKey == note.sender else { return nil }
      if !known {
        guard let secret = hello.answering, invited.contains(secret),
          answered[secret] ?? note.sender == note.sender
        else { return nil }
        answered[secret] = note.sender
      }
    } else {
      guard known else { return nil }
    }
    let received = Received(id: name, sender: note.sender, content: content, order: note.order)
    let later = held.firstIndex {
      $0.note.sender == note.sender && $0.note.order > note.order
    }
    let waiting = Held(note: received, until: today + Numbers.daysKeptUnread, hashes: Set(erase))
    held.insert(waiting, at: later ?? held.endIndex)
    erase = []
    return received
  }
}
