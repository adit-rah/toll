import Foundation
import Promises
import SavedFiles
import Synchronization

/// The phone's disk, with a line in the diary for what becomes of each file. It passes everything on as
/// it came, and only looks at a file's name and the first few letters in it, which say its version.
public final class DiaryDisk: Disk {
  private let disk: any Disk
  private let diary: Diary
  private struct Seen {
    var version: Int?
    /// The version of the next one, written and not in its place yet.
    var next: Int?
    /// What was last said of it, so that the same isn't said at every look.
    var said: String?
  }
  private let seen = Mutex<[SavedFile.ID: Seen]>([:])

  /// `disk` is the phone's own in the app.
  public init(_ disk: any Disk, _ diary: Diary) {
    self.disk = disk
    self.diary = diary
  }

  /// Every file on the one list, in its order, with no line in the diary for looking.
  public func looks(in folders: Folders) -> [FileLook] {
    let odd = seen.withLock { $0.filter { $0.value.said == Self.odd }.keys }
    return Saved.all.filter { $0.place.isFile && $0.age == .now && $0 != .diary }.compactMap {
      saved -> FileLook? in
      guard case .exact(let name) = saved.name, let folder = folders.folder(for: saved.place) else {
        return nil
      }
      return FileLook(name, disk.look(at: folder.appendingPathComponent(name)), odd.contains(name))
    }
  }
  private static let odd = "is an older one, or something in it couldn't be read"

  private func file(_ url: URL) -> (id: SavedFile.ID, beside: Saved.Beside)? {
    let name = url.lastPathComponent
    let row = Saved.all.first {
      $0.place.isFile && $0.age == .now && $0 != .diary && $0.file.writer != .lock
        && $0.covers(fileNamed: name)
    }
    guard let row, let beside = row.beside(fileNamed: name) else { return nil }
    return (row.file.id, beside)
  }

  private func say(_ words: String, of id: SavedFile.ID, _ version: Int? = nil) {
    let isNew = seen.withLock { seen in
      let isNew = seen[id]?.said != words
      seen[id, default: Seen()].said = words
      if let version { seen[id]?.version = version }
      return isNew
    }
    if isNew { diary.add { "file \($0.file(id)) \(words)" } }
  }

  private func failed(_ url: URL, _ error: any Error) {
    guard let (id, beside) = file(url), beside == .theFile || beside == .new else { return }
    say("couldn't be written, \(Self.number(of: error))", of: id)
  }

  /// iPhone's name and number for the error, and none of its words, which may have a path in them.
  static func number(of error: any Error) -> String {
    let error = error as NSError
    let deepest = error.userInfo[NSUnderlyingErrorKey] as? NSError ?? error
    return "\(deepest.domain) \(deepest.code)"
  }

  /// Nearly every file begins with it: `{"schema":3,`. The rest isn't gone through, since a file may be
  /// large and whoever asked for it is waiting.
  static func version(of data: Data) -> Int? {
    let start = Data(#"{"schema":"#.utf8)
    guard data.starts(with: start) else { return nil }
    let digits = data.dropFirst(start.count).prefix(6).prefix { (48...57).contains($0) }
    return Int(String(decoding: digits, as: UTF8.self))
  }

  // MARK: - The disk

  public func look(at url: URL) -> OnDisk {
    let found = disk.look(at: url)
    guard let (id, beside) = file(url), beside == .theFile else { return found }
    switch found {
    case .nothing: break
    case .shut: say("couldn't be opened now", of: id)
    case .data(let data):
      let version = Self.version(of: data)
      let wasOdd = seen.withLock { $0[id]?.said == Self.odd }
      // Reading an odd one again is still reading an odd one.
      if !wasOdd { say("read", of: id, version) }
    }
    return found
  }

  public func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    do { try disk.put(data, at: url, opens: opens, inBackup: inBackup) } catch {
      failed(url, error)
      throw error
    }
    guard let (id, beside) = file(url) else { return }
    if beside == .trying { say(Self.odd, of: id) }
    if beside == .new {
      seen.withLock { $0[id, default: Seen()].next = Self.version(of: data) }
    }
  }

  /// Only the diary's own file is written like this, and that has no line.
  public func extend(_ url: URL, by data: Data, opens: Saved.Opens) throws {
    try disk.extend(url, by: data, opens: opens)
  }

  public func move(_ url: URL, over other: URL) throws {
    do { try disk.move(url, over: other) } catch {
      failed(other, error)
      throw error
    }
    guard let (id, beside) = file(other), beside == .theFile else { return }
    let (before, was, now) = seen.withLock { seen in
      let old = seen[id] ?? Seen()
      seen[id] = Seen(version: old.next ?? old.version, said: "read")
      return (old.said, old.version, old.next)
    }
    if let was, let now, was < now {
      diary.add { "file \($0.file(id)) brought from version \(was) to \(now)" }
    } else if let before, before != "read" {
      diary.add { "file \($0.file(id)) written again" }
    }
  }

  public func copy(_ url: URL, to other: URL) throws {
    try disk.copy(url, to: other)
    guard let (id, beside) = file(other), beside == .aside else { return }
    diary.add { "file \($0.file(id)) has a copy beside it, as it was" }
  }

  public func changed(_ url: URL) -> Date? { disk.changed(url) }
  public func remove(_ url: URL) throws { try disk.remove(url) }
  public func names(in folder: URL) -> [String]? { disk.names(in: folder) }
  public func keepOutOfBackup(_ url: URL) throws { try disk.keepOutOfBackup(url) }
  public func make(folder: URL) throws { try disk.make(folder: folder) }
  public func hold(_ url: URL, _ body: () -> Void) -> Bool { disk.hold(url, body) }
}
