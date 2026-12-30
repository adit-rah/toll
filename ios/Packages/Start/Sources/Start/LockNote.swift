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
    /// What was there is over, and is still to be cleared away.
    var hasOld = false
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
  /// Something can't be written down any more, or can again.
  private let turned: @Sendable () -> Void

  init(
    _ phone: any StartingPhone, _ door: Door,
    whenTurned turned: @escaping @Sendable () -> Void = {}
  ) {
    (self.phone, self.door, self.turned) = (phone, door, turned)
  }

  /// What was last asked is nowhere but in the app's own memory.
  var hasFailed: Bool { state.withLock { $0.hasFailed } }
  var hasOld: Bool { state.withLock { $0.hasOld } }

  /// What the last opening didn't get to do. The first `write` with `takesOver` stands for it too.
  func left() -> [LockAsked.One] { toTakeOver() ?? [] }
  /// The same, and nil while that isn't known.
  func toTakeOver() -> [LockAsked.One]? {
    guard !door.isShut else { return nil }
    let left = read()
    // A file that answers after a deletion began has nothing left to say.
    return door.isShut ? nil : left
  }

  /// After an update, before the lock is asked for anything. The next opening no longer knows which version
  /// was there before this one, and this one may end while the lock is stuck.
  static func dropOld(_ phone: any StartingPhone) {
    guard LockAsked.isVersion(phone.openedBefore, before: phone.openedLast), let file = phone.asked
    else { return }
    switch file.read() {
    case .value(let kept) where kept.isOlder(than: phone.openedBefore),
      .part(let kept, _) where kept.isOlder(than: phone.openedBefore):
      _ = file.delete()
    default: break
    }
  }

  /// Nil while iPhone is locked since a restart, and the file with it. It's read with `state` free:
  /// a file that never answers mustn't hold whoever only asks whether something was saved.
  private func read() -> [LockAsked.One]? {
    if let left = state.withLock({ $0.left }) { return left }
    let found = phone.asked?.read()
    return state.withLock { state in
      guard state.left == nil else { return state.left }
      switch found {
      case .shut: break
      case .value(let kept), .part(let kept, _):
        state.hasOld = kept.isOlder(than: phone.openedBefore)
        state.left = state.hasOld ? [] : kept.all
      case .newer: (state.left, state.isNewer) = ([], true)
      case .nothing, .unreadable, nil: state.left = []
      }
      return state.left
    }
  }

  func write(_ all: [LockAsked.One], takesOver: Bool = false) {
    let begins = state.withLock { state in
      state.now = all
      if takesOver { (state.left, state.hasOld) = ([], false) }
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
    while state.withLock({ state in
      if state.written >= state.asked { state.isWriting = false }
      return state.isWriting
    }) {
      _ = read()
      let (all, count) = state.withLock { state in
        (state.isNewer ? nil : state.left.map { $0 + state.now }, state.asked)
      }
      var isWritten = true
      if !door.isShut, let file = phone.asked {
        isWritten =
          all.map {
            $0.isEmpty
              ? file.delete() : file.write(LockAsked($0, openedBy: phone.openedLast)) == .saved
          } ?? false
      }
      let (done, hasTurned) = state.withLock { state in
        let hasTurned = state.hasFailed == isWritten
        (state.written, state.hasFailed) = (count, !isWritten)
        defer { state.waiting.removeAll { $0.count <= count } }
        return (state.waiting.filter { $0.count <= count }, hasTurned)
      }
      if hasTurned { turned() }
      for one in done { one.one.resume() }
    }
  }
}
