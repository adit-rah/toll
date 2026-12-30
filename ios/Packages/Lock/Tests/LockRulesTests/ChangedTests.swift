import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

// Timed: it waits real seconds for the lock to look again by itself.

/// A page is told when what it was told is wrong, and nobody asked for anything.
@Suite(.serialized) struct ChangedTests {
  /// Hears the lock as the app does, and reads it again every time.
  private final class Page: Sendable {
    let heard = Mutex<[LockStatus]>([])
    var times: Int { heard.withLock { $0.count } }
    init(_ lock: LockHere, at now: Date) {
      lock.whenChanged { [weak self] in
        let status = lock.status(at: now)
        self?.heard.withLock { $0.append(status) }
      }
    }
  }
  private func aWhile(_ seconds: Double = 1.6) async throws {
    try await Task.sleep(for: .seconds(seconds))
  }

  @Test func refusedAfterTheAnswer() async throws {
    let (phone, lock, day) = try await CallsTests.setUp()
    let page = Page(lock, at: day + 6)
    phone.within { $0.refuses = { !$0.name.hasPrefix("night.") } }
    let hours = UsualHours(every: .init(lock: .init(22, 10), unlock: .init(6)))
    #expect(await lock.send(.setUsual(hours), at: day + 5).refusal == nil)
    await lock.isDone()
    #expect(page.heard.withLock { $0.first?.state } == .broken(.timersRefused))
    try await aWhile()
    #expect(page.times == 1)
  }

  /// The app hears it as long as it's open. Kept wrongly, each time would take more of the thread's room
  /// than the one before.
  @Test func hearingItOftenTakesNoMoreRoom() async throws {
    let (_, lock, _) = try await CallsTests.setUp()
    let depths = Mutex<[Int]>([])
    lock.whenChanged { depths.withLock { $0.append(Thread.callStackReturnAddresses.count) } }
    for _ in 0..<50 { lock.hasChanged() }
    let all = depths.withLock { $0 }
    #expect(all.count == 50 && all.first == all.last, "\(all)")
  }

  /// The timers were all taken, so what the answer said is still so.
  @Test func aChangeThatWentWellIsNoNews() async throws {
    let (phone, lock, day) = try await CallsTests.setUp()
    let page = Page(lock, at: day + 6)
    let hours = UsualHours(every: .init(lock: .init(22, 10), unlock: .init(6)))
    let answer = await lock.send(.setUsual(hours), at: day + 5)
    for _ in 0..<13 { #expect(lock.status(at: day + 5) == answer.status) }
    await lock.isDone()
    _ = phone.since()
    try await aWhile()
    for _ in 0..<13 { _ = lock.status(at: day + 6) }
    try await aWhile()
    let calls = phone.since()
    #expect(page.times == 0 && (1...4).contains(calls.asks), "\(calls)")
  }

  /// The monitor opened apps and had no room to write it, and the page is still up.
  @Test(arguments: [false, true]) func openedWithoutAWord(isUnreadable: Bool) async throws {
    let (phone, lock, day) = try await CallsTests.setUp()
    let now = day + 7 * 3600
    await lock.ask(.lockNow(from: .app), at: now)
    let page = Page(lock, at: now + 5)
    phone.within {
      if isUnreadable { $0.saved = .unreadable }
      $0.shields = [:]
    }
    // Nobody can know yet, and it isn't called open on a guess.
    #expect(lock.status(at: now + 5).isLocked)
    try await aWhile()
    #expect(page.heard.withLock { $0.map(\.isLocked) } == [false])
    #expect(!lock.status(at: now + 5).isLocked)
  }

  /// It said broken, and they're locked.
  @Test func lockedWithoutAWord() async throws {
    let (phone, lock, day) = try await CallsTests.setUp()
    let now = day + 7 * 3600
    await lock.ask(.lockNow(from: .app), at: now)
    let shields = phone.within { phone in
      defer { phone.shields = [:] }
      return phone.shields
    }
    let page = Page(lock, at: now + 5)
    _ = lock.status(at: now + 5)
    try await aWhile()
    #expect(!lock.status(at: now + 5).isLocked)
    phone.within { $0.shields = shields }
    _ = lock.status(at: now + 5)
    try await aWhile()
    #expect(page.heard.withLock { $0.map(\.isLocked) } == [false, true])
  }

  /// The monitor and a locked app's buttons are new programs at every call, with little time. A look that
  /// opens nothing the file knows of opens nothing else.
  @Test func anExtensionOpensOnlyWhatIsShut() async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    func opens(_ command: LockCommand?, _ wake: LockWake, _ after: Double) async -> Int {
      _ = phone.since()
      await StaleMemoryBreakerTests.other(on: phone).ask(command, wake, at: day + after)
      return phone.since().opens
    }
    let night = "night.2310-0700"
    #expect(await opens(nil, .place, 60) == 0)
    #expect(await opens(nil, .timer(night, isStart: true), 33_000) == 0)
    #expect(await opens(nil, .tap, 33_100) == 0)
    #expect(await opens(.unlock(.fiveMinutes), .tap, 33_200) <= 1)
    #expect(await opens(.lockAgain, .tap, 33_300) == 0)
    #expect(await opens(nil, .timer(night, isStart: false), 17 * 3600) == 1)
    // Those that come after an unlock time open everything.
    #expect(await opens(nil, .timer("check.0700", isStart: true), 17 * 3600 + 300) >= 19)
  }
}
