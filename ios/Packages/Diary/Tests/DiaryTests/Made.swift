import Foundation
import Promises
import SavedFiles
import Synchronization

@testable import Diary

/// A clock that's set by hand, and a diary that goes by it.
final class Clock: Sendable {
  private let held = Mutex(Date(timeIntervalSince1970: 1_772_580_000))
  var now: Date { held.withLock { $0 } }
  func pass(_ seconds: Double) { held.withLock { $0 += seconds } }
  func diary() -> Diary { Diary { [self] in now } }
}

/// In every place where a person's own words can go. Nothing the diary says may have it.
let secret = "Quillon"

func snapshot(at now: Date, _ lock: LockStatus? = nil) -> Snapshot {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(secondsFromGMT: 3600) ?? .gmt
  return Snapshot(
    now: now, calendar: calendar,
    lock: lock
      ?? LockStatus(
        .open, span: Span(lock: now + 3600, unlock: now + 9 * 3600), apps: 3, unlocksLeft: 3,
        version: 1),
    sky: SkyPlace(
      city: secret, latitude: 0, longitude: 0, timeZone: "GMT", snowyWinters: false))
}

/// A folder of its own, gone afterwards.
func inFolders(_ body: (Folders) throws -> Void) throws {
  let home = FileManager.default.temporaryDirectory.appendingPathComponent(
    "diary-\(UUID().uuidString)")
  let folders = Folders(shared: home.appendingPathComponent("shared"), own: home)
  let caches = home.appendingPathComponent("Library/Caches")
  try FileManager.default.createDirectory(at: caches, withIntermediateDirectories: true)
  try FileManager.default.createDirectory(at: folders.kept, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: home) }
  try body(folders)
}

/// The app started again on what's in `folder`, with all it had to read or write behind it.
func opened(_ clock: Clock, in folder: URL, _ disk: any Disk = PhoneDisk()) -> Diary {
  let diary = clock.diary()
  diary.note(.started)
  diary.begin(in: folder, disk)
  diary.waitForFile()
  return diary
}

/// The phone's disk until the app is killed: at that many things done to it, the last one half.
final class KilledDisk: Disk {
  private let disk = PhoneDisk()
  private let left: Mutex<Int>
  init(after steps: Int) { left = Mutex(steps) }
  struct Killed: Error {}

  /// Whether this one is the last, which only gets half-way.
  private func isLast() throws -> Bool {
    try left.withLock { left in
      left -= 1
      if left < 0 { throw Killed() }
      return left == 0
    }
  }
  var wasKilled: Bool { left.withLock { $0 <= 0 } }

  func look(at url: URL) -> OnDisk { disk.look(at: url) }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    let part = try isLast() ? data.prefix(data.count / 2) : data
    try disk.put(part, at: url, opens: opens, inBackup: inBackup)
  }
  func extend(_ url: URL, by data: Data, opens: Saved.Opens) throws {
    let part = try isLast() ? data.prefix(data.count / 2) : data
    try disk.extend(url, by: part, opens: opens)
  }
  func move(_ url: URL, over other: URL) throws {
    if try !isLast() { try disk.move(url, over: other) }
  }
  func copy(_ url: URL, to other: URL) throws { throw Killed() }
  func changed(_ url: URL) -> Date? { nil }
  func remove(_ url: URL) throws { if !wasKilled { try disk.remove(url) } }
  func names(in folder: URL) -> [String]? { nil }
  func keepOutOfBackup(_ url: URL) throws {}
  func make(folder: URL) throws {}
  func hold(_ url: URL, _ body: () -> Void) -> Bool { false }
}

/// A disk that's full, or that nobody may read yet.
struct BadDisk: Disk {
  var isFull = false
  var isSealed = false
  private let disk = PhoneDisk()
  init(isFull: Bool = false, isSealed: Bool = false) {
    (self.isFull, self.isSealed) = (isFull, isSealed)
  }

  func look(at url: URL) -> OnDisk { isSealed ? .shut : disk.look(at: url) }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    if isFull || isSealed { throw NSError(domain: NSPOSIXErrorDomain, code: 28) }
    try disk.put(data, at: url, opens: opens, inBackup: inBackup)
  }
  func extend(_ url: URL, by data: Data, opens: Saved.Opens) throws {
    if isFull || isSealed { throw NSError(domain: NSPOSIXErrorDomain, code: 28) }
    try disk.extend(url, by: data, opens: opens)
  }
  func move(_ url: URL, over other: URL) throws { try disk.move(url, over: other) }
  func copy(_ url: URL, to other: URL) throws { try disk.copy(url, to: other) }
  func changed(_ url: URL) -> Date? { disk.changed(url) }
  func remove(_ url: URL) throws { try disk.remove(url) }
  func names(in folder: URL) -> [String]? { disk.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws {}
  func make(folder: URL) throws { try disk.make(folder: folder) }
  func hold(_ url: URL, _ body: () -> Void) -> Bool { disk.hold(url, body) }
}
