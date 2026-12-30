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

/// The lock's file, for several programs on one made-up phone: one at a time.
final class OneAtATime: Sendable {
  private let free = DispatchSemaphore(value: 1)
  func alone(_ body: () -> Void) {
    free.wait()
    body()
    free.signal()
  }
}

extension LockHere {
  /// Every made-up phone is made here, and says whose turn it is. Without that the lock takes the folder of
  /// the computer the tests run on: a Mac has one, and all the made-up phones would wait for each other.
  static func madeUp(
    phone: String?, access: (@Sendable () -> Access)?, lastBook: LastBook?,
    alone: @escaping @Sendable (() -> Void) -> Void,
    make: @escaping @Sendable (PhoneLock.Known, LastBook?) -> PhoneLock?
  ) -> LockHere {
    LockHere(phone: phone, access: access, lastBook: lastBook, alone: alone, make: make)
  }
}

extension CountedPhone {
  /// Time goes by. Only setting `now` is somebody setting the clock.
  @discardableResult func goes(to date: Date) -> Date {
    within { phone in
      let seconds = (phone.ticks?.seconds ?? 0) + date.timeIntervalSince(phone.now)
      (phone.now, phone.ticks) = (date, Ticks(boot: "0", seconds: seconds))
    }
    return date
  }
  /// Whether someone who's let out gets out, though iPhone doesn't answer about their timer. It's given half a
  /// second to, and a busy computer takes longer.
  func opens() async throws -> Bool {
    for _ in 0..<24_000 where within({ !$0.shields.isEmpty }) {
      try await Task.sleep(for: .milliseconds(10))
    }
    return within { $0.shields.isEmpty }
  }
  /// The next call of this kind isn't answered until the gate opens. All others are. The way out asks for the
  /// look a minute later first, so the timer that locks again is its second.
  func hangsOnce(_ call: Call, skips: Int = 0, _ gate: Gate) {
    let left = Mutex(skips)
    hangs.now = { made in
      let isIt = left.withLock { left in
        guard made == call else { return false }
        defer { left -= 1 }
        return left == 0
      }
      if isIt { gate.pass() }
    }
  }
  /// The app, or without a `LastBook` the monitor and a locked app's buttons. `waits` is what stands between
  /// asking and having the file.
  func program(
    _ turn: OneAtATime, isApp: Bool, waits: @escaping @Sendable () -> Void = {}
  ) -> LockHere {
    let access: @Sendable () -> Access = { [self] in within { $0.access } }
    return LockHere.madeUp(
      phone: nil, access: isApp ? access : nil, lastBook: isApp ? LastBook(used) : nil,
      alone: { body in
        waits()
        turn.alone(body)
      },
      make: { [self] (known: PhoneLock.Known, last: LastBook?) -> PhoneLock? in
        var known = known
        known.ticks = within { $0.ticks } ?? known.ticks
        return PhoneLock(
          self, self, in: .current, known, lastBook: last, clock: { [self] in within { $0.now } })
      })
  }
}

/// For work that may stand at a gate. The tests share a few threads, on some computers one, and whoever opens
/// the gate needs one of them.
func onAThread<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
  await withCheckedContinuation { waiting in
    Thread.detachNewThread { waiting.resume(returning: work()) }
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

/// What a test wants called, which it can change. In a `Mutex` by itself, a closure gets one call deeper each
/// time it's read, and after some thousands a Mac's thread has no room left. Inside something it doesn't.
final class Hook<Call: Sendable>: Sendable {
  private struct Kept { let call: @Sendable (Call) -> Void }
  private let kept = Mutex<Kept?>(nil)
  var now: (@Sendable (Call) -> Void)? {
    get { kept.withLock { $0 }?.call }
    set { kept.withLock { $0 = newValue.map { Kept(call: $0) } } }
  }
}

extension BareWayOut {
  /// On a made-up phone, which says what time it is by now. `disk` is where its mark goes: without one it's as
  /// if there were no room for it.
  init(
    _ phone: MadeUpIPhone, through calls: (any ScreenTime)? = nil,
    disk: @escaping @Sendable () -> (any LockDisk)? = { nil }, look: @escaping () -> Void = {},
    wait: @escaping (TimeInterval) -> Void = { _ in }, forget: @escaping () -> Void = {}
  ) {
    self.init(
      calls ?? phone, clock: { phone.now }, disk: disk, look: look, wait: wait, forget: forget)
  }
  init(
    _ phone: CountedPhone, disk: @escaping @Sendable () -> (any LockDisk)? = { nil },
    look: @escaping () -> Void = {}
  ) {
    self.init(
      phone, clock: { phone.within { $0.now } }, disk: disk, look: look, wait: { _ in },
      forget: phone.used.again)
  }
}
