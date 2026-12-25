import Foundation
import Promises

/// What's sealed: the note, and what the phone that wrote it understands.
struct Envelope: Codable {
  var note: NoteContent
  var reads: Int?

  init(note: NoteContent, reads: Int?) {
    self.note = note
    self.reads = reads
  }

  init?(_ data: Data) {
    let decoder = JSONDecoder()
    if let read = try? decoder.decode(Envelope.self, from: data) {
      self = read
    } else if let plain = Self.plainly(data),
      let read = try? decoder.decode(Envelope.self, from: plain)
    {
      self = read
    } else {
      return nil
    }
  }

  /// A shape or frame from a later version is read as plain panes or a white one: better than two
  /// people who can't become friends until one of them updates. It stays so, after an update too,
  /// until that friend next changes their window.
  private static func plainly(_ data: Data) -> Data? {
    guard var top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
      var note = top["note"] as? [String: Any]
    else { return nil }
    func plain(_ look: Any?) -> Any? {
      guard var look = look as? [String: Any] else { return look }
      if WindowLook.Shape(rawValue: look["shape"] as? String ?? "") == nil {
        look["shape"] = WindowLook.Shape.panes.rawValue
      }
      if WindowLook.Frame(rawValue: look["frame"] as? String ?? "") == nil {
        look["frame"] = WindowLook.Frame.white.rawValue
      }
      return look
    }
    if var window = note["window"] as? [String: Any] {
      window["_0"] = plain(window["_0"])
      note["window"] = window
    } else if var hello = note["hello"] as? [String: Any],
      var about = hello["_0"] as? [String: Any]
    {
      about["look"] = plain(about["look"])
      hello["_0"] = about
      note["hello"] = hello
    } else {
      return nil
    }
    top["note"] = note
    return try? JSONSerialization.data(withJSONObject: top)
  }
}

// A friend may have a newer version. What this one can't read stays on this phone for a while, and the
// server is told it's done with like any other, so its sender learns nothing from it.
extension Inbox {
  struct Kept: Codable, Sendable, Equatable {
    var name: String
    var sender: Data
    var order: UInt64
    var data: Data
    var sent: Int
    var until: Int
    /// It came from a friend, so it goes if they're taken down.
    var known: Bool
  }

  struct Shut: Codable, Sendable, Equatable {
    var bytes: Data
    /// A note is judged fresh or stale by the day it arrived, however late it's read.
    var came: Date
  }

  public mutating func keep(shut bytes: Data, at now: Date) {
    guard !shut.contains(where: { $0.bytes == bytes }) else { return }
    shut.append(Shut(bytes: bytes, came: now))
    shut = Array(shut.suffix(Numbers.mostShut))
  }

  mutating func keep(_ note: Kept) {
    // Only what has the shape of a note: anything else is noise.
    let object = try? JSONSerialization.jsonObject(with: note.data) as? [String: Any]
    guard object?["note"] != nil else { return }
    kept.append(note)
    while kept.filter({ $0.sender == note.sender }).count > Numbers.mostKeptFromOne,
      let oldest = kept.firstIndex(where: { $0.sender == note.sender })
    {
      kept.remove(at: oldest)
    }
    while kept.count > Numbers.mostKept
      || kept.reduce(0, { $0 + $1.data.count }) > Numbers.mostKeptBytes
    {
      // Whoever isn't a friend yet goes first, so a stranger's notes can't push a friend's out.
      kept.remove(at: kept.firstIndex { !$0.known } ?? 0)
    }
  }

  /// Takes what can be read by now, and lets go of what's too old. `invited` is the secrets of links
  /// that a note sent on that day may have answered.
  public mutating func revisit<Failure: Error>(
    _ sealer: Sealer, friends: Set<Data>, at now: Date,
    invited: (Int) throws(Failure) -> Set<String>,
    reading: ((Data) -> (note: NoteContent, reads: Int?)?)? = nil
  ) throws(Failure) {
    let today = Sealer.day(now)
    kept.removeAll { $0.until < today }
    shut.removeAll { Sealer.day($0.came) + Numbers.daysKeptUnread < today }
    for entry in shut {
      guard let opened = try? sealer.open(SealedNote(bytes: entry.bytes, shows: false)) else {
        continue
      }
      let links = try invited(opened.runsOut - Numbers.daysToLive)
      shut.removeAll { $0 == entry }
      take(opened, friends: friends, invited: links, at: entry.came)
    }
    for entry in kept.sorted(by: { $0.order < $1.order }) {
      let read: (note: NoteContent, reads: Int?)
      if let reading {
        guard let later = reading(entry.data) else { continue }
        read = later
      } else {
        guard let envelope = Envelope(entry.data), envelope.note.isPlain else { continue }
        read = (envelope.note, envelope.reads)
      }
      let known =
        friends.contains(entry.sender)
        || held.contains {
          if case .hello = $0.note.content { $0.note.sender == entry.sender } else { false }
        }
      let note = Received(
        id: entry.name, sender: entry.sender, content: read.note, order: entry.order,
        reads: read.reads)
      let links = try invited(entry.sent)
      _ = admit(note, known: known, invited: links, today: today, hashes: [])
      kept.removeAll { $0 == entry }
    }
  }
}
