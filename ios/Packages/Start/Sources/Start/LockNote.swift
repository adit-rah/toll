import Foundation
import SavedFiles
import Synchronization

/// The file with what was asked of the lock. It has a thread of its own, so that nobody who waits for the
/// lock keeps a tap from being written down.
final class LockNote: Sendable {
  private struct State {
    /// From the opening before. It stays in the file until someone has taken it over. Nil until it has
    /// been read, and nothing is written over what couldn't be.
    var left: [LockAsked.One]?
    /// Only a newer version of the app may change what it wrote.
    var isNewer = false
    /// Such as on a full disk.
    var hasFailed = false
    var now: [LockAsked.One] = []
    /// Counts what's to be in the file, and what is.
    var asked = 0
    var written = 0
    var isWriting = false
    var waiting: [(count: Int, one: CheckedContinuation<Void, Never>)] = []
  }
  private let state = Mutex(State())
  private let phone: any StartingPhone
  private let door: Door
  private let pen = DispatchQueue(label: "asked of the lock", qos: .userInitiated)

  init(_ phone: any StartingPhone, _ door: Door) { (self.phone, self.door) = (phone, door) }

  /// What the last opening didn't get to do. The first `write` with `takesOver` stands for it too.
  func left() -> [LockAsked.One] { toTakeOver() ?? [] }
  /// The same, and nil while that isn't known.
  func toTakeOver() -> [LockAsked.One]? { door.isShut ? nil : state.withLock { read(&$0) } }

  /// Nil while iPhone is locked since a restart, and the file with it.
  private func read(_ state: inout State) -> [LockAsked.One]? {
    if state.left == nil {
      switch phone.asked?.read() {
      case .shut: break
      case .value(let kept), .part(let kept, _): state.left = kept.all
      case .newer: (state.left, state.isNewer) = ([], true)
      case .nothing, .unreadable, nil: state.left = []
      }
    }
    return state.left
  }

  func write(_ all: [LockAsked.One], takesOver: Bool = false) {
    let begins = state.withLock { state in
      state.now = all
      if takesOver { state.left = [] }
      state.asked += 1
      defer { state.isWriting = true }
      return !state.isWriting
    }
    if begins { pen.async { [self] in writeAll() } }
  }

  /// Once there may be room again. The files know of what they couldn't save, and leave it alone for a
  /// while unless they're told.
  func tryAgain() {
    guard state.withLock({ $0.hasFailed }) else { return }
    Task.detached { [self] in
      await phone.saveWhatWaits()
      if let now = state.withLock({ $0.hasFailed ? $0.now : nil }) { write(now) }
    }
  }

  /// Comes back once all that was asked by now is written down, or is known not to be.
  func written() async {
    await withCheckedContinuation { one in
      let isWritten = state.withLock { state in
        if state.written >= state.asked { return true }
        state.waiting.append((state.asked, one))
        return false
      }
      if isWritten { one.resume() }
    }
  }

  private func writeAll() {
    while let (all, count) = state.withLock({ state -> ([LockAsked.One]?, Int)? in
      guard state.written < state.asked else {
        state.isWriting = false
        return nil
      }
      let left = read(&state)
      return (state.isNewer ? nil : left.map { $0 + state.now }, state.asked)
    }) {
      var isWritten = true
      if let all, !door.isShut, let file = phone.asked {
        isWritten = all.isEmpty ? file.delete() : file.write(LockAsked(all)) == .saved
      }
      let done = state.withLock { state in
        (state.written, state.hasFailed) = (count, !isWritten)
        defer { state.waiting.removeAll { $0.count <= count } }
        return state.waiting.filter { $0.count <= count }
      }
      for one in done { one.one.resume() }
    }
  }
}
