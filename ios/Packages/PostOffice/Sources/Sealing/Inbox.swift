import Foundation

/// A note that's to be believed: from a friend or answering an invitation, still in time, and new.
public struct Received: Sendable, Equatable {
  public let sender: Data
  public let content: NoteContent
}

/// What this phone remembers so that no note is taken twice, and the pieces of one still arriving.
/// Both are forgotten when the note could no longer be taken anyway.
public struct Inbox: Codable, Sendable, Equatable {
  private var seen: [String: Int] = [:]
  private var pieces: [String: Pieces] = [:]

  private struct Pieces: Codable, Sendable, Equatable {
    var runsOut: Int
    var parts: Int
    var have: [Int: Data] = [:]
  }

  public init() {}

  /// `friends` are the public keys of friends. Anyone else is heard only when they say hello.
  public mutating func take(_ note: Opened, friends: Set<Data>, at now: Date) -> Received? {
    let today = Sealer.day(now)
    seen = seen.filter { $0.value >= today }
    pieces = pieces.filter { $0.value.runsOut >= today }
    // A day past the usual life allows for a sender whose clock is ahead.
    guard note.runsOut >= today, note.runsOut <= today + Numbers.daysToLive + 1 else { return nil }
    let name = (note.sender + note.id).urlSafe
    guard seen[name] == nil else { return nil }
    var whole = note.data
    if note.parts > 1 {
      guard friends.contains(note.sender) else { return nil }
      var held = pieces[name] ?? Pieces(runsOut: note.runsOut, parts: note.parts)
      held.have[note.part] = note.data
      pieces[name] = held
      guard held.have.count == held.parts else { return nil }
      whole = (0..<held.parts).reduce(into: Data()) { $0.append(held.have[$1] ?? Data()) }
      pieces[name] = nil
    }
    seen[name] = note.runsOut
    guard let content = try? JSONDecoder().decode(NoteContent.self, from: whole) else { return nil }
    if case .hello(let hello) = content {
      // The key a hello asks to be written back to has to be the one that sealed it.
      guard hello.box.publicKey == note.sender else { return nil }
    } else {
      guard friends.contains(note.sender) else { return nil }
    }
    return Received(sender: note.sender, content: content)
  }
}
