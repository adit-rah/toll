import Foundation
import SavedFiles
import Synchronization

/// The phone's disk, which remembers the number of the last error. A store only says that saving
/// failed, and a report needs to say how.
final class NotingDisk: Disk {
  private let disk: any Disk
  private let noted = Mutex<String?>(nil)

  init(_ disk: any Disk) { self.disk = disk }

  /// Taken once.
  func takeError() -> String? {
    noted.withLock { noted in
      defer { noted = nil }
      return noted
    }
  }

  private func note<T>(_ body: () throws -> T) throws -> T {
    do { return try body() } catch {
      let number = Self.number(of: error)
      noted.withLock { $0 = number }
      throw error
    }
  }

  /// The one underneath says more: "no space left" and not "couldn't write".
  static func number(of error: any Error) -> String {
    let error = error as NSError
    let deepest = error.userInfo[NSUnderlyingErrorKey] as? NSError ?? error
    return "\(deepest.domain) \(deepest.code)"
  }

  func look(at url: URL) -> OnDisk { disk.look(at: url) }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    try note { try disk.put(data, at: url, opens: opens, inBackup: inBackup) }
  }
  func move(_ url: URL, over other: URL) throws { try note { try disk.move(url, over: other) } }
  func copy(_ url: URL, to other: URL) throws { try note { try disk.copy(url, to: other) } }
  func changed(_ url: URL) -> Date? { disk.changed(url) }
  func remove(_ url: URL) throws { try disk.remove(url) }
  func names(in folder: URL) -> [String]? { disk.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws { try note { try disk.keepOutOfBackup(url) } }
  func make(folder: URL) throws { try note { try disk.make(folder: folder) } }
  func hold(_ url: URL, _ body: () -> Void) -> Bool { disk.hold(url, body) }
}
