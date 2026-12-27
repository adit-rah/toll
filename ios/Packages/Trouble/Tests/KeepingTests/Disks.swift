import Foundation
import SavedFiles
import Synchronization

@testable import Keeping

/// A disk in memory that can be full, locked or taken.
final class TestDisk: Disk {
  struct Failed: Error {}
  struct State {
    var files: [String: Data] = [:]
    var isFull = false
    /// Old files can't be opened, and new ones can be made: how a locked phone is.
    var isLocked = false
    /// No new file is made, whatever its name.
    var takesNothing = false
    var writes = 0
  }
  let state = Mutex(State())

  func set(_ edit: (inout State) -> Void) { state.withLock { edit(&$0) } }
  func has(_ name: String) -> Bool { state.withLock { $0.files["/kept/" + name] != nil } }
  var writes: Int { state.withLock { $0.writes } }

  func look(at url: URL) -> OnDisk {
    state.withLock { state in
      guard let data = state.files[url.path] else { return .nothing }
      return state.isLocked ? .shut : .data(data)
    }
  }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    try state.withLock {
      $0.writes += 1
      if $0.isFull || $0.takesNothing { throw Failed() }
      $0.files[url.path] = data
    }
  }
  func move(_ url: URL, over other: URL) throws {
    try state.withLock {
      guard let data = $0.files.removeValue(forKey: url.path) else { throw Failed() }
      $0.files[other.path] = data
    }
  }
  func copy(_ url: URL, to other: URL) throws {
    state.withLock { $0.files[other.path] = $0.files[url.path] }
  }
  func changed(_ url: URL) -> Date? { nil }
  func remove(_ url: URL) throws { state.withLock { $0.files[url.path] = nil } }
  func names(in folder: URL) -> [String]? {
    state.withLock { $0.files.keys.map { URL(filePath: $0).lastPathComponent } }
  }
  func keepOutOfBackup(_ url: URL) throws {}
  func make(folder: URL) throws {}
  func hold(_ url: URL, _ body: () -> Void) -> Bool {
    body()
    return true
  }
}

final class TestClock: Sendable {
  private let time = Mutex(Date(timeIntervalSince1970: 1_798_140_000))
  var now: Date { time.withLock { $0 } }
  func pass(_ seconds: TimeInterval) { time.withLock { $0 += seconds } }
}

extension Saved {
  static var waitingPlan: Saved { plan.waiting! }
  static var waitingMessages: Saved { messages.waiting! }
}
