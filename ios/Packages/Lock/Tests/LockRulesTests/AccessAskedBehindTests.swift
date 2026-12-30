import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// Whether the app may lock is a question to another program too, and at a cold start it can take seconds. No page
/// waits for it, and nobody who wants out.
@Suite(.serialized) struct AccessAskedBehindTests {
  /// Locked, and the app is opened: nothing in it knows anything yet but what the file says.
  private struct Opened {
    let phone: CountedPhone
    let app: LockHere
    let now: Date
    init() async throws {
      let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
      let turn = OneAtATime()
      let now = phone.goes(to: day + 9 * 3600 + 2400)
      await phone.program(turn, isApp: false).ask(nil, .place, at: now)
      #expect(phone.within { !$0.shields.isEmpty })
      (self.phone, self.now) = (phone, now)
      app = phone.program(turn, isApp: true)
    }
    /// No question of this kind is answered until the gate opens.
    func hangs(_ call: CountedPhone.Call, _ gate: Gate) {
      phone.hangs.now = { if $0 == call { gate.pass() } }
    }
    func isOut() -> Bool { phone.within { $0.shields.isEmpty } }
  }

  @Test func aPageSaysWhatTheFileSaysMeanwhile() async throws {
    let opened = try await Opened()
    let (lock, now) = (opened.app, opened.now)
    let gate = Gate()
    defer { gate.open() }
    opened.hangs(.access, gate)
    let isDone = await isDoneAnyway {
      await onAThread {
        #expect(lock.status(at: now).isLocked)
        #expect(lock.would(.unlock(.urgent), at: now).refusal == nil)
      }
    }
    #expect(isDone)
  }

  /// It was taken away while the app was closed. The page is told as soon as iPhone has said so.
  @Test func anotherAnswerIsToldToThePage() async throws {
    let opened = try await Opened()
    let (lock, now) = (opened.app, opened.now)
    let gate = Gate()
    defer { gate.open() }
    let told = Mutex(0)
    lock.whenChanged { told.withLock { $0 += 1 } }
    opened.phone.within { $0.access = .off }
    opened.hangs(.access, gate)
    // The file still says locked, and nothing here may say they're open before iPhone has.
    let isDone = await isDoneAnyway {
      await onAThread { #expect(lock.status(at: now).isLocked) }
    }
    try #require(isDone)
    #expect(await gate.isReached())
    gate.open()
    for _ in 0..<24_000 where told.withLock({ $0 }) == 0 {
      try await Task.sleep(for: .milliseconds(10))
    }
    #expect(told.withLock { $0 } > 0)
    #expect(lock.status(at: now).state == .broken(.accessOff))
  }

  /// Something else in the app reads the lock right after iPhone's answer, before that was compared with what the
  /// page was told. The page still says what it said, so it's told all the same, and once.
  @Test func somebodyElseWhoReadsDoesntHideItFromThePage() async throws {
    let opened = try await Opened()
    let (lock, now) = (opened.app, opened.now)
    let gate = Gate()
    defer { gate.open() }
    let told = Mutex(0)
    lock.whenChanged {
      told.withLock { $0 += 1 }
      _ = lock.status(at: now)
    }
    opened.phone.within { $0.access = .off }
    // The first call after that answer.
    opened.phone.hangsOnce(.list, gate)
    #expect(lock.status(at: now).isLocked)
    #expect(await gate.isReached())
    #expect(lock.status(at: now).state == .broken(.accessOff))
    gate.open()
    for _ in 0..<500 where told.withLock({ $0 }) == 0 {
      try await Task.sleep(for: .milliseconds(10))
    }
    try await Task.sleep(for: .seconds(2))
    #expect(told.withLock { $0 } == 1)
  }

  /// The one asked first is answered last. What was heard since stays.
  @Test func anOldAnswerDoesntReplaceANewerOne() {
    let last = LastBook(WayOutUsed())
    #expect(last.access == nil)
    let (first, second) = (last.asksAccess(), last.asksAccess())
    last.hears(.allowed, to: second)
    last.hears(.notAsked, to: first)
    #expect(last.access == .allowed)
  }

  /// The app's first look hangs at its very first question, or at the first about timers. They tap a way out.
  @Test(
    arguments: [LockCommand.unlock(.urgent), .unlockForHelp, .imUp],
    [CountedPhone.Call.access, .list])
  func theyreOutWhileTheFirstLookHangs(_ way: LockCommand, _ call: CountedPhone.Call) async throws {
    let opened = try await Opened()
    let (lock, phone) = (opened.app, opened.phone)
    if way == .imUp { phone.goes(to: opened.now + 7 * 3600) }
    let now = phone.within { $0.now }
    let gate = Gate()
    defer { gate.open() }
    // Whoever asks about access waits, now and later. The list is another matter: the way out needs it too.
    if call == .access { opened.hangs(call, gate) } else { phone.hangsOnce(call, gate) }
    let look = Task { await lock.look(at: now) }
    #expect(await gate.isReached())
    let isDone = await isDoneAnyway {
      await onAThread { #expect(lock.status(at: now).isLocked) }
      let answer = await lock.send(way, at: now + 1)
      #expect(answer.refusal == nil && !answer.status.isLocked)
    }
    #expect(isDone && opened.isOut())
    // The look goes on, and shuts nothing again.
    gate.open()
    await look.value
    #expect(opened.isOut())
  }

  /// The same with the way out that asks no lock.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp, .imUp])
  func withoutTheLockTheyreOutToo(_ way: LockCommand) async throws {
    let opened = try await Opened()
    let (lock, phone, now) = (opened.app, opened.phone, opened.now)
    let gate = Gate()
    defer { gate.open() }
    opened.hangs(.access, gate)
    let look = Task { await lock.look(at: now) }
    #expect(await gate.isReached())
    let isDone = await isDoneAnyway {
      await onAThread { _ = BareWayOut(phone).open(at: now, in: .current, way) }
    }
    #expect(isDone && opened.isOut())
    gate.open()
    await look.value
    #expect(way == .imUp || opened.isOut())
  }
}
