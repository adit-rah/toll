import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// Looks side by side, through the lock as programs have it.
@Suite(.serialized) struct OutOfTurnBreakerTests {
  private struct Night {
    let phone: CountedPhone
    let (slow, other, third): (SlowProgram, SlowProgram, SlowProgram)
    let (app, button, monitor): (LockHere, LockHere, LockHere)
    let day: Date
    /// 11:40 pm, locked since 11:10 pm.
    var night: Date { day + 9 * 3600 + 2400 }
    var morning: Date { day + 17 * 3600 }

    init() async throws {
      let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
      (self.phone, self.day) = (phone, day)
      let turn = OneAtATime()
      (slow, other, third) = (SlowProgram(phone), SlowProgram(phone), SlowProgram(phone))
      app = slow.here(isApp: true) { turn.alone($0) }
      button = other.here(isApp: false) { turn.alone($0) }
      monitor = third.here(isApp: false) { turn.alone($0) }
      await monitor.ask(nil, .timer("night.2310-0700", isStart: true), at: set(day + 33_000))
      await app.ask(nil, at: set(night))
      // iPhone has made its calls for tonight by then.
      for _ in 0..<3 { _ = phone.within { $0.calls(at: $0.now) } }
      #expect(isShut)
    }
    var isShut: Bool { phone.within { !$0.shields.isEmpty } }
    var timers: [String] { phone.within { $0.timers.keys.sorted() } }
    @discardableResult func set(_ now: Date) -> Date {
      phone.within { $0.now = now }
      return now
    }
    /// The phone is in use until then, and only iPhone's timers wake the lock.
    func use(from: Date, to end: Date) async {
      var now = from
      while now < end {
        now += 60
        set(now)
        for call in phone.within({ $0.calls(at: now) }) { await monitor.ask(nil, call, at: now) }
      }
    }
  }

  /// The app was slow for a little over 3 seconds. "It's urgent" on a locked app had just gone past it.
  @Test func theSlowOneComesBackAsAppsOpen() async throws {
    let all = try await Night()
    let (first, second) = (Gate(), Gate())
    defer { for gate in [first, second] { gate.open() } }
    all.slow.holds(.list, first)
    let look = Task { await all.app.ask(nil, at: all.night) }
    #expect(await first.isReached())
    // It has its timer, and is about to open apps.
    all.other.holds(.open, second)
    let tap = Task { await all.button.ask(.unlock(.urgent), .tap, at: all.night) }
    #expect(await second.isReached())
    first.open()
    _ = await look.value
    second.open()
    let answer = await tap.value
    #expect(answer?.refusal == nil)
    let left = all.timers
    #expect(!all.isShut && left.contains { $0.hasPrefix("relock.") }, "\(left)")
    await all.use(from: all.night, to: all.night + 3 * 3600)
    #expect(all.isShut, "open 3 hours after 'It's urgent'")
  }

  /// The same, and the slow look had read the file just before the tap was written down.
  @Test func theSlowOneUndoesTheTap() async throws {
    let all = try await Night()
    let (first, second, again) = (Gate(), Gate(), Gate())
    defer { for gate in [first, second, again] { gate.open() } }
    all.slow.holds(.list, first)
    let look = Task { await all.app.ask(nil, at: all.night) }
    #expect(await first.isReached())
    all.other.holds(.list, second)
    let tap = Task { await all.button.ask(.unlock(.urgent), .tap, at: all.night) }
    #expect(await second.isReached())
    all.slow.holds(.list, again)
    // `again` is for the look afresh.
    first.open()
    #expect(await again.isReached())
    second.open()
    #expect(await tap.value?.refusal == nil && !all.isShut)
    again.open()
    _ = await look.value
    #expect(!all.isShut, "locked again at once, and the tap was answered with done")
  }

  /// Nobody is stuck. One look takes 2.8 seconds, a tap is next, and the monitor waits behind both: its 3
  /// seconds are over just after the tap got its turn.
  @Test func theThirdInLine() async throws {
    let all = try await Night()
    let (first, second) = (Gate(), Gate())
    defer { for gate in [first, second] { gate.open() } }
    all.slow.holds(.list, first)
    Task { await all.app.ask(nil, at: all.night) }
    #expect(await first.isReached())
    all.other.holds(.open, second)
    let tap = Task { await all.button.ask(.unlock(.urgent), .tap, at: all.night) }
    try await Task.sleep(for: .seconds(0.4))
    let call = Task { await all.monitor.ask(nil, .place, at: all.night) }
    try await Task.sleep(for: .seconds(2.4))
    first.open()
    #expect(await second.isReached())
    _ = await call.value
    second.open()
    #expect(await tap.value?.refusal == nil)
    let left = all.timers
    // After a second in line the tap opened them without the lock, with a timer of its own.
    let locksAgain = left.contains {
      $0.hasPrefix("relock.") || LockBook.endOfWayOut($0) == all.night + LockNumbers.unlocked
    }
    #expect(!all.isShut && locksAgain, "\(left)")
    await all.use(from: all.night, to: all.night + 3 * 3600)
    #expect(all.isShut, "open 3 hours after 'It's urgent'")
  }

  /// "Delete everything" is slow, and the monitor goes past it in the middle.
  @Test func deletingIsPassed() async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    // The night's own shield is open by then, and the empty ones are next.
    all.slow.holds(.open, skips: OldNames.shields.count + 1, gate)
    let deletion = Task { await all.app.ask(.deleteEverything, at: all.night) }
    #expect(await gate.isReached())
    await all.monitor.ask(nil, .place, at: all.night)
    gate.open()
    let answer = await deletion.value
    #expect(answer?.refusal == nil && !all.isShut, "\(all.timers)")
    await all.use(from: all.night, to: all.morning + 6 * 3600)
    #expect(!all.isShut, "locked at 1 pm, with nothing left of the lock")
  }

  /// Two are stuck, one behind the other, and a third goes past both.
  @Test(arguments: [SlowProgram.Call.list, .start, .open], [SlowProgram.Call.list, .shut, .ask])
  func twoAreStuck(tapAt: SlowProgram.Call, lookAt: SlowProgram.Call) async throws {
    let all = try await Night()
    let (first, second) = (Gate(), Gate())
    defer { for gate in [first, second] { gate.open() } }
    all.slow.holds(lookAt, first)
    let look = Task { await all.app.ask(nil, at: all.night) }
    #expect(await first.isReached())
    all.other.holds(tapAt, second)
    let tap = Task { await all.button.ask(.unlock(.urgent), .tap, at: all.night) }
    #expect(await second.isReached())
    try await Task.sleep(for: .seconds(3))
    #expect(!all.isShut, "still locked 3 seconds after 'It's urgent'")
    all.set(all.morning)
    await all.monitor.ask(
      nil, .timer("night.2310-0700", isStart: false), at: all.morning)
    #expect(!all.isShut)
    first.open()
    second.open()
    _ = await look.value
    let answer = await tap.value
    // The lock had no answer within a second, so they may have none.
    #expect(!all.isShut && answer?.status.isLocked != true)
    await all.use(from: all.morning, to: all.morning + 600)
    #expect(!all.isShut)
  }

  /// With a full disk a look can't leave its mark, and then nothing tells it that others went past.
  @Test func stuckOnAFullDisk() async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    all.phone.within { $0.canWrite = false }
    all.slow.holds(.shut, gate)
    let look = Task { await all.app.ask(nil, at: all.night) }
    #expect(await gate.isReached())
    await all.use(from: all.morning - 120, to: all.morning + 600)
    #expect(!all.isShut)
    gate.open()
    _ = await look.value
    #expect(!all.isShut, "locked at 7:10 am")
    await all.use(from: all.morning + 600, to: all.morning + 4 * 3600)
    #expect(!all.isShut, "locked at 11 am")
  }

  /// Writing the file takes long, and someone taps meanwhile.
  @Test func theFileIsWrittenLate() async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    all.slow.holds(.put(LockFiles.book), gate)
    let look = Task { await all.app.ask(nil, at: all.night) }
    #expect(await gate.isReached())
    // Nobody writes beside it, so the tap comes after.
    let tap = Task { await all.button.ask(.unlock(.urgent), .tap, at: all.night) }
    try await Task.sleep(for: .seconds(1))
    gate.open()
    _ = await look.value
    #expect(await tap.value?.refusal == nil)
    #expect(!all.isShut, "the older file won, and the tap is lost")
  }

  enum Asked: CaseIterable { case look, lockNow, lockAgain, urgent, times }

  /// iPhone suspends the app while it waits for its turn, or right after it got it. It goes on hours
  /// later, and still has the time from before.
  @Test(arguments: Asked.allCases, [false, true])
  func suspendedBeforeItBegan(asked: Asked, isMorning: Bool) async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    let program = SlowProgram(all.phone)
    let app = program.here(isApp: true) { body in
      gate.pass()
      body()
    }
    let command: LockCommand? =
      switch asked {
      case .look: nil
      case .lockNow: .lockNow(from: .app)
      case .lockAgain: .lockAgain
      case .urgent: .unlock(.urgent)
      case .times: .setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(8))))
      }
    // Asked in the night and going on in the morning, or asked at 2 pm and going on in the next night.
    let then = isMorning ? all.night : all.day + 86_400
    let later = isMorning ? all.morning + 3600 : all.night + 86_400
    if !isMorning { await all.use(from: all.night, to: then) }
    all.set(then)
    let look = Task { await app.ask(command, at: then) }
    #expect(await gate.isReached())
    await all.use(from: then, to: later)
    #expect(all.isShut == !isMorning)
    gate.open()
    _ = await look.value
    await app.isDone()
    #expect(all.isShut == !isMorning, "\(asked), at \(later)")
    await all.use(from: later, to: later + 1800)
    #expect(all.isShut == !isMorning, "\(asked), half an hour after \(later)")
  }

  /// Screen Time answers nobody, and they go on tapping. Each tap has a thread until then, and when all of
  /// them wake at once the phone is left as it should be.
  @Test func fiftyTaps() async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    func threads() -> Int {
      (try? FileManager.default.contentsOfDirectory(atPath: "/proc/self/task").count) ?? 0
    }
    let before = threads()
    all.slow.before.now = { call in if call == .list { gate.pass() } }
    let commands: [LockCommand] = [
      .unlock(.urgent), .lockAgain, .setRules(NightRules(unlocksAWeek: 2)), .unlock(.fiveMinutes),
      .skipTonight,
    ]
    let taps = (0..<50).map { index in
      Task { await all.app.ask(commands[index % commands.count], at: all.night) }
    }
    try await Task.sleep(for: .seconds(3 + 1))
    let most = threads() - before
    #expect(most < 70, "\(most) more threads, \(gate.held) asking Screen Time")
    // The monitor isn't held up by any of them.
    all.set(all.morning)
    let isDone = await isDoneAnyway {
      await all.monitor.ask(nil, .timer("night.2310-0700", isStart: false), at: all.morning)
    }
    #expect(isDone && !all.isShut)
    gate.open()
    for tap in taps { _ = await tap.value }
    #expect(!all.isShut)
    await all.use(from: all.morning, to: all.morning + 300)
    #expect(!all.isShut)
  }
}
