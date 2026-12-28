import Foundation
import LockRules
import Synchronization

/// What the app last read, and the file it was in. The file is opened every time, since other programs
/// write it too, but the same one isn't worked out twice.
final class LastBook: Sendable {
  private struct Kept {
    let data: Data
    let book: LockBook
    let lost: [String]
  }
  private let kept = Mutex<Kept?>(nil)

  func book(in data: Data) -> (LockBook, lost: [String])? {
    kept.withLock { $0.flatMap { $0.data == data ? ($0.book, $0.lost) : nil } }
  }
  func keep(_ book: LockBook, _ lost: [String], from data: Data) {
    kept.withLock { $0 = Kept(data: data, book: book, lost: lost) }
  }
  /// The file is gone, and so is what was in it.
  func forget() { kept.withLock { $0 = nil } }
}
