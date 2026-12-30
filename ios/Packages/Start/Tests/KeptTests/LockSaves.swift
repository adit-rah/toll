import Foundation
import LockRules
import Synchronization

@testable import LockDevice

private final class OneFile: LockDisk, Sendable {
  private let files: Mutex<[String: Data]>
  init(_ files: [String: Data] = [:]) { self.files = Mutex(files) }

  func look(at name: String) -> OnDisk {
    files.withLock { $0[name] }.map(OnDisk.data) ?? .nothing
  }
  func put(_ data: Data, at name: String) -> Bool {
    files.withLock { $0[name] = data }
    return true
  }
  func remove(_ name: String) { files.withLock { $0[name] = nil } }
  func move(_ name: String, to other: String) -> Bool {
    files.withLock { files in
      guard let data = files.removeValue(forKey: name) else { return false }
      files[other] = data
      return true
    }
  }
  /// It's written once.
  func stamp(of name: String) -> Stamp { look(at: name) == .nothing ? .none : .file([1]) }
  func hasEarlierLock() -> Bool { false }
}

extension Saves where Value == LockBook {
  private struct NotSaved: Error {}

  /// The lock's own way to its file.
  static let theLock = Saves(
    write: { book in
      let disk = OneFile()
      guard LockFiles(disk: disk).write(book, spare: LockSpare(until: nil), beside: false),
        case .data(let data) = disk.look(at: LockFiles.book)
      else { throw NotSaved() }
      return data
    },
    read: { data in
      let files = LockFiles(disk: OneFile([LockFiles.book: data]))
      guard case .book(let book, let lost) = files.read(keeps: false, wasHere: { false }) else {
        return nil
      }
      return (book, Set(lost))
    })
}
