import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// A look that Screen Time never answers holds the lock's file for as long as the app is open. Apps still
/// open at the unlock time and at every way out, and when the look goes on after all it undoes nothing.
@Suite(.serialized) struct StuckLookTests {
  private struct Stuck {
    let phone: CountedPhone
    let app: LockHere
    let monitor: LockHere
    let gate = Gate()
    let day: Date
    /// 11:40 pm.
    var night: Date { day + 9 * 3600 + 2400 }
    var morning: Date { day + 17 * 3600 }

    /// Locked since 11:10 pm.
    init() async throws {
      let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
      let turn = OneAtATime()
      (self.phone, self.day) = (phone, day)
      app = phone.program(turn, isApp: true)
      monitor = phone.program(turn, isApp: false)
      await monitor.ask(nil, .timer("night.2310-0700", isStart: true), at: set(day + 33_000))
      await app.ask(nil, at: day + 33_000)
      #expect(isShut)
    }
    var isShut: Bool { phone.within { !$0.shields.isEmpty } }
    var isTrue: Bool {
      phone.within { phone in
        let status = LockRun(phone as FakePhone, in: .current).status(at: phone.now)
        return status.isLocked == !phone.shields.isEmpty
      }
    }
    @discardableResult func set(_ now: Date) -> Date {
      phone.within { $0.now = now }
      return now
    }
    /// The app asks this, and Screen Time doesn't answer the first call of that kind.
    func hang(_ command: LockCommand?, at call: CountedPhone.Call) async -> Task<LockAnswer?, Never>
    {
      phone.hangsOnce(call, gate)
      let asked = Task { [app, night] in await app.ask(command, at: night) }
      set(night)
      #expect(await gate.isReached())
      return asked
    }
  }

  /// What the app was at when it got stuck, and the call that wasn't answered.
  private static let ways: [(LockCommand?, CountedPhone.Call)] = [
    (nil, .list), (nil, .ask), (nil, .shut), (.setRules(NightRules(unlocksAWeek: 2)), .list),
    (.unlock(.fiveMinutes), .start), (.saveDaytime(DaytimeLock.anHour), .start),
    (.unlock(.urgent), .open), (.unlock(.urgent), .start),
  ]

  @Test(arguments: 0..<8) func appsOpenInTheMorning(way: Int) async throws {
    let stuck = try await Stuck()
    defer { stuck.gate.open() }
    let (command, call) = Self.ways[way]
    let asked = await stuck.hang(command, at: call)
    // iPhone gives the monitor only so long.
    stuck.set(stuck.morning)
    let isSoon = await isSoon(LockNumbers.turn + 1.5) {
      await stuck.monitor.ask(
        nil, .timer("night.2310-0700", isStart: false), at: stuck.morning)
    }
    #expect(isSoon && !stuck.isShut)
    // It wakes an hour later, and knows only of last night.
    stuck.set(stuck.morning + 3600)
    stuck.gate.open()
    _ = await asked.value
    await stuck.app.isDone()
    #expect(!stuck.isShut && stuck.isTrue)
    #expect(!stuck.app.status(at: stuck.morning + 3600).isLocked)
    // The next night locks.
    let evening = stuck.set(stuck.day + 33_000 + 86_400)
    await stuck.monitor.ask(nil, .timer("night.2310-0700", isStart: true), at: evening)
    #expect(stuck.isShut && stuck.isTrue)
  }

  /// "It's urgent" on a locked app, which is another program.
  @Test(arguments: 0..<8) func aButtonGoesPast(way: Int) async throws {
    let stuck = try await Stuck()
    defer { stuck.gate.open() }
    let (command, call) = Self.ways[way]
    let asked = await stuck.hang(command, at: call)
    let isSoon = await isSoon(LockNumbers.turn + 1.5) {
      await stuck.monitor.ask(.unlock(.urgent), .tap, at: stuck.set(stuck.night + 60))
    }
    #expect(isSoon && !stuck.isShut)
    stuck.set(stuck.night + 90)
    stuck.gate.open()
    _ = await asked.value
    await stuck.app.isDone()
    #expect(!stuck.isShut && stuck.isTrue)
    try await locksAgain(stuck, from: stuck.night + 60)
  }

  /// The app gave the lock a second, and opened apps without it.
  @Test(arguments: 0..<8, [false, true]) func theBareWayOutHolds(way: Int, isPassed: Bool)
    async throws
  {
    let stuck = try await Stuck()
    defer { stuck.gate.open() }
    let (command, call) = Self.ways[way]
    let asked = await stuck.hang(command, at: call)
    let end = BareWayOut(stuck.phone, wait: { _ in }, forget: WayOutUsed.again)
      .open(at: stuck.set(stuck.night + 1), in: .current).locksAgain
    #expect(end != nil && !stuck.isShut)
    // The lock is still asked, behind it, and may get past.
    let behind = Task { await stuck.app.ask(.unlock(.urgent), at: stuck.night) }
    if isPassed { _ = await behind.value }
    #expect(!stuck.isShut)
    stuck.gate.open()
    _ = await asked.value
    _ = await behind.value
    await stuck.app.isDone()
    #expect(!stuck.isShut && stuck.isTrue)
    try await locksAgain(stuck, from: stuck.night)
  }

  /// One of iPhone's own timers locks them, and nobody opens the app.
  private func locksAgain(_ stuck: Stuck, from opened: Date) async throws {
    var now = opened + 60
    while now < opened + 25 * 60, !stuck.isShut {
      now += 60
      stuck.set(now)
      for call in stuck.phone.within({ $0.calls(at: now) }) {
        await stuck.monitor.ask(nil, call, at: now)
      }
      if now < opened + LockNumbers.unlocked - 60 { #expect(!stuck.isShut) }
    }
    #expect(stuck.isShut && stuck.isTrue)
    let used = stuck.phone.within {
      LockRun($0 as FakePhone, in: .current).phone.book?.note?.urgent
    }
    #expect(used == 1)
  }

  /// While they're locked a place is saved for the morning. What was written down before anyone went past was
  /// done. What wasn't is refused, and not done late.
  @Test(arguments: [false, true]) func theAnswerIsTrue(isWritten: Bool) async throws {
    let stuck = try await Stuck()
    defer { stuck.gate.open() }
    let place = SavedPlace(
      id: UUID(), name: "", latitude: 0, longitude: 0, meters: 1, isHome: true)
    let asked = await stuck.hang(.savePlace(place), at: isWritten ? .shut : .list)
    await stuck.monitor.ask(nil, .place, at: stuck.set(stuck.night + 60))
    stuck.gate.open()
    let answer = await asked.value
    #expect(answer?.refusal == (isWritten ? nil : .readOnly))
    #expect(stuck.app.book.later.count == (isWritten ? 1 : 0))
    #expect(answer?.status.isLocked == true && stuck.isShut)
    await stuck.app.ask(.savePlace(place), at: stuck.set(stuck.night + 100))
    #expect(stuck.app.book.later.count == 1)
    #expect(stuck.isShut && stuck.isTrue)
  }

  /// A look that only took long, with nobody after it, does all of it.
  @Test func slowIsNotStuck() async throws {
    let stuck = try await Stuck()
    defer { stuck.gate.open() }
    let asked = await stuck.hang(.unlock(.urgent), at: .start)
    try await Task.sleep(for: .seconds(LockNumbers.turn + 0.3))
    stuck.gate.open()
    #expect(await asked.value?.refusal == nil)
    #expect(!stuck.isShut && stuck.isTrue)
    try await locksAgain(stuck, from: stuck.night)
  }
}

extension DaytimeLock {
  fileprivate static let anHour = DaytimeLock(
    id: UUID(), name: "", weekdays: Set(1...7), from: .init(15), to: .init(16))
}

extension FakePhone {
  fileprivate var book: LockBook? {
    if case .book(let book, _) = peek() { book } else { nil }
  }
}
