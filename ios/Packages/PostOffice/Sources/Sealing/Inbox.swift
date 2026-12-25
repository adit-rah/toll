import Foundation
import Promises

/// What has arrived on this phone, saved in one piece: notes the friends part hasn't taken yet, what's
/// been seen so no note is taken twice, the pieces of one still arriving, and what the server can be
/// told to erase. A note is in here before the server is told, so a crash at any point loses none.
public struct Inbox: Codable, Sendable, Equatable {
  private var seen: [String: Int] = [:]
  private var pieces: [String: Pieces] = [:]
  private var held: [Held] = []
  /// Hashes of the notes dealt with that the server may still have.
  public var toErase: [String] = []

  private struct Pieces: Codable, Sendable, Equatable {
    var runsOut: Int
    var parts: Int
    var have: [Int: Data] = [:]
  }

  private struct Held: Codable, Sendable, Equatable {
    var note: Received
    var until: Int
  }

  public init() {}

  /// Read and not yet `done`, oldest first.
  public var unread: [Received] { held.map(\.note) }

  public mutating func done(_ ids: Set<String>) {
    held.removeAll { ids.contains($0.note.id) }
  }

  /// `friends` are the public keys of friends. Anyone else is heard only when they say hello, and
  /// what they send after it is kept too: the friends part may not have taken the hello in yet.
  @discardableResult
  public mutating func take(_ note: Opened, friends: Set<Data>, at now: Date) -> Received? {
    let today = Sealer.day(now)
    seen = seen.filter { $0.value >= today }
    pieces = pieces.filter { $0.value.runsOut >= today }
    held.removeAll { $0.until < today }
    // A day past the usual life allows for a sender whose clock is ahead.
    guard note.runsOut >= today, note.runsOut <= today + Numbers.daysToLive + 1 else { return nil }
    let name = (note.sender + note.id).urlSafe
    guard seen[name] == nil else { return nil }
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
      pieces[name] = got
      guard got.have.count == got.parts else { return nil }
      whole = (0..<got.parts).reduce(into: Data()) { $0.append(got.have[$1] ?? Data()) }
      pieces[name] = nil
    }
    seen[name] = note.runsOut
    guard let content = try? JSONDecoder().decode(NoteContent.self, from: whole) else { return nil }
    if case .hello(let hello) = content {
      // The key a hello asks to be written back to has to be the one that sealed it.
      guard hello.box.publicKey == note.sender else { return nil }
    } else {
      guard known else { return nil }
    }
    let received = Received(id: name, sender: note.sender, content: content)
    held.append(Held(note: received, until: today + Numbers.daysKeptUnread))
    return received
  }
}
