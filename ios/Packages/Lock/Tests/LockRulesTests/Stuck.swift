import Foundation
import Promises
import Synchronization

@testable import LockDevice
@testable import LockRules

/// Where a call to Screen Time that isn't answered waits. Opened at the end, so no thread is left behind.
final class Gate: Sendable {
  private let isOpen = Mutex(false)
  private let count = Mutex(0)
  /// How many have come this far.
  var held: Int { count.withLock { $0 } }
  func pass() {
    count.withLock { $0 += 1 }
    while !isOpen.withLock({ $0 }) { Thread.sleep(forTimeInterval: 0.005) }
  }
  func open() { isOpen.withLock { $0 = true } }
  func isReached(_ number: Int = 1) async -> Bool {
    for _ in 0..<24_000 where held < number { try? await Task.sleep(for: .milliseconds(10)) }
    return held == number
  }
}

/// The lock's file, for several programs on one made-up phone: one at a time, and only so long.
final class OneAtATime: Sendable {
  private let free = DispatchSemaphore(value: 1)
  private let count = Mutex(0)
  /// How often someone waited long enough and went past.
  var passed: Int { count.withLock { $0 } }
  func alone(_ body: () -> Void) {
    let isMine = free.wait(timeout: .now() + LockNumbers.turn) == .success
    if !isMine { count.withLock { $0 += 1 } }
    body()
    if isMine { free.signal() }
  }
}

extension CountedPhone {
  /// The next call of this kind isn't answered until the gate opens. All others are.
  func hangsOnce(_ call: Call, _ gate: Gate) {
    let isNext = Mutex(true)
    hangs.withLock {
      $0 = { made in
        let isIt = isNext.withLock { next in
          defer { if made == call { next = false } }
          return next && made == call
        }
        if isIt { gate.pass() }
      }
    }
  }
  /// The app, or without a `LastBook` the monitor and a locked app's buttons.
  func program(_ turn: OneAtATime, isApp: Bool) -> LockHere {
    let access: @Sendable () -> Access = { [self] in within { $0.access } }
    return LockHere(
      phone: nil, access: isApp ? access : nil, lastBook: isApp ? LastBook() : nil,
      alone: { turn.alone($0) },
      make: { [self] (known: PhoneLock.Known, last: LastBook?) -> PhoneLock? in
        var known = known
        // This computer's own say that a test's clock was set.
        known.ticks = nil
        return PhoneLock(
          self, self, in: .current, known, lastBook: last, clock: { [self] in within { $0.now } })
      })
  }
}

/// Whether `work` is done though the gate is still shut. Work that waits for the gate never is, and a computer
/// that's running every other test as well can take minutes over the rest. A thread of its own tells the time.
func isDoneAnyway(_ work: @escaping @Sendable () async -> Void) async -> Bool {
  let isTold = Mutex(false)
  return await withCheckedContinuation { waiting in
    let tell = { @Sendable (isDone: Bool) in
      let isFirst = isTold.withLock { told in
        defer { told = true }
        return !told
      }
      if isFirst { waiting.resume(returning: isDone) }
    }
    Thread.detachNewThread {
      Thread.sleep(forTimeInterval: 240)
      tell(false)
    }
    Task.detached {
      await work()
      tell(true)
    }
  }
}
