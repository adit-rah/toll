import Foundation
import LockRules
import Synchronization

/// The mark of the bare way out, `lock-out`, for whoever leaves it there. The disk may never answer, and
/// that holds nobody up: it's given a moment, and after that nothing more is asked of it.
final class OutOnDisk: Sendable {
  private enum Known { case nothing, isThere, isStuck }
  private let disk: @Sendable () -> (any LockDisk)?
  private let alone: @Sendable (() -> Void) -> Void
  private let known = Mutex(Known.nothing)
  /// `alone` has the lock's files to itself, and may wait for that.
  init(
    _ disk: @escaping @Sendable () -> (any LockDisk)?,
    alone: @escaping @Sendable (() -> Void) -> Void = { $0() }
  ) { (self.disk, self.alone) = (disk, alone) }

  /// Beside those that no look has taken in yet: help lasts longer than "It's urgent" right after it.
  func leave(_ name: String) {
    let put = Aside { [disk] in
      guard let disk = disk() else { return false }
      var names = LockFiles(disk: disk).wayOut().map(LockBook.waysOut) ?? []
      names.removeAll { $0 == name }
      names.append(name)
      return disk.put(
        Data(names.suffix(LockNumbers.marks).joined(separator: "\n").utf8), at: LockFiles.out)
    }
    let isPut = put.value(within: LockNumbers.markLasts)
    known.withLock { $0 = isPut.map { $0 ? .isThere : .nothing } ?? .isStuck }
  }

  /// It opens nothing any more. A look that finds the mark without this can't know: iPhone may have put the app to
  /// sleep in the middle of it. One that has taken the mark in minds it, and needn't from now on.
  func isOver(_ name: String) {
    let put = Aside { [disk, alone] in
      guard let disk = disk() else { return }
      let files = LockFiles(disk: disk)
      alone {
        LookTurn.forget(name, in: files)
        guard var names = files.wayOut().map(LockBook.waysOut),
          let index = names.firstIndex(of: name)
        else { return }
        names[index] = LockBook.over(name)
        _ = disk.put(Data(names.joined(separator: "\n").utf8), at: LockFiles.out)
      }
    }
    _ = put.value(within: LockNumbers.markLasts)
  }

  /// Nil when nobody can say, because it never got there or the disk is stuck. False once a look has taken it
  /// in: then the lock knows better.
  func isThere(_ name: String) -> Bool? {
    guard known.withLock({ $0 }) == .isThere else { return nil }
    let look = Aside { [disk] in
      disk().map { LockFiles(disk: $0).wayOut().map(LockBook.waysOut)?.contains(name) ?? false }
    }
    guard let isIt = look.value(within: LockNumbers.markLasts) else {
      known.withLock { $0 = .isStuck }
      return nil
    }
    return isIt
  }
}

/// Work on a thread of its own, for someone who waits only so long. What never answers holds up nobody then.
final class Aside<T: Sendable>: Sendable {
  private let result = Mutex<T?>(nil)
  private let isDone = DispatchSemaphore(value: 0)
  init(_ work: @escaping @Sendable () -> T) {
    let thread = Thread { [self] in
      let value = work()
      result.withLock { $0 = value }
      isDone.signal()
    }
    thread.qualityOfService = .userInitiated
    thread.start()
  }
  func value(within time: TimeInterval) -> T? {
    if isDone.wait(timeout: .now() + time) == .success { isDone.signal() }
    return result.withLock { $0 }
  }
  func value() -> T {
    while true {
      isDone.wait()
      isDone.signal()
      if let value = result.withLock({ $0 }) { return value }
    }
  }
}
