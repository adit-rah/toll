import Foundation
import Synchronization

@testable import SavedFiles

/// A disk that can fail, fill up or lose power at any step, and remembers how each file was made.
final class PretendDisk: Disk {
  struct File: Equatable {
    var data: Data
    var opens = Saved.Opens.afterFirstUnlock
    var inBackup = true
    /// When it was written or put aside.
    var at = Date.distantPast
  }
  enum Trouble: Equatable {
    case none
    /// This one step fails, and the program goes on.
    case failsAt(Int)
    /// The phone dies at this step: nothing after it happens.
    case stopsAt(Int)
    /// No room for anything new. Removing and renaming still work.
    case full
  }
  struct Failed: Error {}

  private struct State {
    var files: [String: File] = [:]
    var trouble = Trouble.none
    var now = Date.distantPast
    var steps = 0
    /// Locked since a restart: only what opens always can be opened.
    var isLocked = false
    var stopped = false
    var stuck: Set<String> = []
    var hidesNames = false
    /// Folders kept out of every backup.
    var outOfBackup: Set<String> = []
  }
  private let state = Mutex(State())
  private let turn = NSLock()

  init(_ files: [String: File] = [:]) { state.withLock { $0.files = files } }

  var files: [String: File] { state.withLock { $0.files } }
  var steps: Int { state.withLock { $0.steps } }
  func put(_ text: String, at path: String) {
    state.withLock { $0.files[path] = File(data: Data(text.utf8)) }
  }
  /// What was on it at another moment, such as when the app stopped.
  func become(_ files: [String: File]) { state.withLock { $0.files = files } }
  /// From here on, counted from the next step.
  func set(_ trouble: Trouble) {
    state.withLock {
      $0.trouble = trouble
      $0.steps = 0
      $0.stopped = false
    }
  }
  /// The time by the phone's clock.
  func pass(to now: Date) { state.withLock { $0.now = now } }
  /// These can't be removed.
  func stick(_ paths: Set<String>) { state.withLock { $0.stuck = paths } }
  /// Nobody can tell what's in a folder.
  func hideNames() { state.withLock { $0.hidesNames = true } }
  /// What a backup of this phone would hold.
  var inBackup: [String] {
    state.withLock { state in
      state.files.filter { path, file in
        file.inBackup && !state.outOfBackup.contains { path.hasPrefix($0 + "/") }
      }.keys.sorted()
    }
  }
  /// The phone died, and nothing more happens until the next `set`.
  func stop() { state.withLock { $0.stopped = true } }
  func lock(_ isLocked: Bool) { state.withLock { $0.isLocked = isLocked } }

  /// Whether this step is done, and whether half of it is.
  private func step(
    needsRoom: Bool = false, _ body: (inout State) throws -> Void,
    half: (inout State) -> Void = { _ in }
  ) throws {
    try state.withLock { state in
      if state.stopped { throw Failed() }
      state.steps += 1
      let fails =
        switch state.trouble {
        case .none: false
        case .failsAt(let step): step == state.steps
        case .stopsAt(let step): step == state.steps
        case .full: needsRoom
        }
      if fails {
        half(&state)
        if case .stopsAt = state.trouble { state.stopped = true }
        throw Failed()
      }
      try body(&state)
    }
  }

  func look(at url: URL) -> OnDisk {
    state.withLock { state in
      guard !state.stopped else { return .shut }
      guard let file = state.files[url.path] else { return .nothing }
      return state.isLocked && file.opens != .always ? .shut : .data(file.data)
    }
  }

  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    try step(needsRoom: true) {
      $0.files[url.path] = File(data: data, opens: opens, inBackup: inBackup, at: $0.now)
    } half: {
      $0.files[url.path] = File(
        data: data.prefix(data.count / 2), opens: opens, inBackup: inBackup, at: $0.now)
    }
  }

  func move(_ url: URL, over other: URL) throws {
    try step { state in
      guard let file = state.files.removeValue(forKey: url.path) else { throw Failed() }
      state.files[other.path] = file
    }
  }

  func copy(_ url: URL, to other: URL) throws {
    try step { state in
      guard let file = state.files[url.path], state.files[other.path] == nil else { throw Failed() }
      state.files[other.path] = file
      state.files[other.path]?.at = state.now
    }
  }

  func changed(_ url: URL) -> Date? { state.withLock { $0.files[url.path]?.at } }

  func remove(_ url: URL) throws {
    try step { state in
      if state.stuck.contains(url.path) { throw Failed() }
      state.files = state.files.filter { $0.key != url.path && !$0.key.hasPrefix(url.path + "/") }
    }
  }

  func keepOutOfBackup(_ url: URL) throws {
    try step { state in
      if state.files[url.path] != nil {
        state.files[url.path]?.inBackup = false
      } else {
        state.outOfBackup.insert(url.path)
      }
    }
  }

  func make(folder: URL) throws { try step { _ in } }

  func names(in folder: URL) -> [String]? {
    state.withLock { state in
      guard !state.stopped, !state.hidesNames else { return nil }
      let start = folder.path + "/"
      return Set(
        state.files.keys.filter { $0.hasPrefix(start) }
          .map { String($0.dropFirst(start.count).prefix { $0 != "/" }) }
      ).sorted()
    }
  }

  func hold(_ url: URL, _ body: () -> Void) -> Bool {
    guard !state.withLock({ $0.stopped }) else { return false }
    turn.lock()
    defer { turn.unlock() }
    body()
    return true
  }
}
