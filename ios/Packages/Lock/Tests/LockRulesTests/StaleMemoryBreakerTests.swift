import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

// Timed: it waits real seconds for the lock to look again by itself.

/// The app stays open and remembers how its own last look left the phone, while the monitor and a locked
/// app's buttons change it. A second later the page has to be true.
@Suite(.serialized) struct StaleMemoryBreakerTests {
  /// Without the seconds this computer has been on, which say that a test's clock was set.
  private static func made(_ phone: CountedPhone, isApp: Bool) -> LockHere {
    let access: @Sendable () -> Access = { phone.within { $0.access } }
    return LockHere.madeUp(
      phone: nil, access: isApp ? access : nil,
      lastBook: isApp ? LastBook(phone.used) : nil, alone: phone.turn.alone,
      make: { (known: PhoneLock.Known, last: LastBook?) -> PhoneLock? in
        var known = known
        known.ticks = nil
        return PhoneLock(phone, phone, in: .current, known, lastBook: last)
      })
  }
  /// Any program but the app. It remembers nothing from one call to the next.
  static func other(on phone: CountedPhone) -> LockHere { made(phone, isApp: false) }
  /// At 2 pm, with 11:10 pm to 7:00 am set up and nothing locked.
  static func setUp() async throws -> (CountedPhone, LockHere, Date) {
    let (phone, _, day) = try await CallsTests.setUp()
    let app = made(phone, isApp: true)
    await app.ask(nil, at: day)
    return (phone, app, day)
  }
  static func truth(_ phone: CountedPhone, at now: Date) -> LockStatus {
    phone.within { LockRun($0 as FakePhone, in: .current).status(at: now) }
  }

  /// What a page shows, a little over a second after it was first drawn.
  private func settled(_ lock: LockHere, at now: Date) async throws -> LockStatus {
    _ = lock.status(at: now)
    try await Task.sleep(for: .seconds(1.3))
    return lock.status(at: now)
  }

  /// The disk is full at the unlock time. The monitor opens apps and can't write it down.
  @Test func openedByTheMonitorOnAFullDisk() async throws {
    let (phone, lock, day) = try await Self.setUp()
    let monitor = Self.other(on: phone)
    await monitor.ask(nil, .timer("night.2310-0700", isStart: true), at: day + 33_000)
    await lock.ask(nil, at: day + 34_000)
    #expect(lock.status(at: day + 34_000).isLocked)
    phone.within { $0.canWrite = false }
    let morning = day + 17 * 3600
    await monitor.ask(nil, .timer("night.2310-0700", isStart: false), at: morning)
    #expect(phone.within { $0.shields.isEmpty })
    let status = try await settled(lock, at: morning + 5)
    #expect(status.state == Self.truth(phone, at: morning + 5).state)
  }

  /// The monitor is stopped at the unlock time, after apps opened and before that was written.
  @Test func stoppedAsAppsOpen() async throws {
    let (phone, lock, day) = try await Self.setUp()
    let monitor = Self.other(on: phone)
    await monitor.ask(nil, .timer("night.2310-0700", isStart: true), at: day + 33_000)
    await lock.ask(nil, at: day + 34_000)
    let morning = day + 17 * 3600
    for steps in 0..<20 where phone.within({ !$0.shields.isEmpty }) {
      phone.within { $0.steps = steps }
      await monitor.ask(nil, .timer("night.2310-0700", isStart: false), at: morning)
      phone.within { $0.steps = nil }
    }
    let status = try await settled(lock, at: morning + 5)
    #expect(status.state == Self.truth(phone, at: morning + 5).state)
  }

  /// "It's urgent" on a locked app, with a full disk and the app open behind it.
  @Test func openedByAButtonOnAFullDisk() async throws {
    let (phone, lock, day) = try await Self.setUp()
    let now = day + 8 * 3600
    await lock.ask(.lockNow(from: .app), at: now)
    phone.within { $0.canWrite = false }
    await Self.other(on: phone).ask(.unlock(.urgent), .tap, at: now + 60)
    #expect(phone.within { $0.shields.isEmpty })
    let status = try await settled(lock, at: now + 65)
    #expect(status.isLocked == Self.truth(phone, at: now + 65).isLocked)
  }

  /// The monitor has written that apps are locked, and iPhone takes 2 seconds to lock them.
  @Test func aSlowLock() async throws {
    let (phone, lock, day) = try await Self.setUp()
    let now = day + 9 * 3600 + 600
    // Stopped right after the file, and going on later.
    var shields: [String: AppChoice] = [:]
    await Self.other(on: phone).ask(.lockNow(from: .widget), .tap, at: now)
    phone.within { (shields, $0.shields) = ($0.shields, [:]) }
    _ = try await settled(lock, at: now)
    phone.within { [shields] in $0.shields = shields }
    let status = try await settled(lock, at: now + 5)
    #expect(status.isLocked, "\(status.state)")
  }

  /// Everything but the night's own timer is refused. The answer came before that was known.
  @Test func refusedAfterTheAnswer() async throws {
    let (phone, lock, day) = try await Self.setUp()
    phone.within { $0.refuses = { !$0.name.hasPrefix("night.") } }
    let hours = UsualHours(every: .init(lock: .init(22, 10), unlock: .init(6)))
    let answer = await lock.send(.setUsual(hours), at: day + 5)
    await lock.isDone()
    let after = lock.status(at: day + 6)
    #expect(answer.refusal == nil && after.state == .broken(.timersRefused))
    #expect(after.state == Self.truth(phone, at: day + 6).state)
  }

  /// Any program does anything, and may be stopped anywhere or find no room.
  @Test(arguments: 0..<8) func inAnyOrder(seed: Int) async throws {
    let (phone, lock, day) = try await Self.setUp()
    var dice = Dice(seed: UInt64(seed) &* 101 &+ 7)
    var now = day
    var story: [String] = []
    let id = UUID()
    for _ in 0..<250 {
      now += Double(Int.random(in: 1...90, using: &dice)) * 60
      phone.within { $0.now = now }
      let calls = phone.within { $0.calls(at: now) }
      let index = Int.random(in: 0..<14, using: &dice)
      let commands: [LockCommand?] = [
        nil, nil, .lockNow(from: .widget), .unlock(.urgent), .unlock(.fiveMinutes), .lockAgain,
        .imUp, .skipTonight, .useUsualTonight, .setRules(NightRules()),
        .saveDaytime(
          DaytimeLock(
            id: id, name: "", weekdays: Set(1...7),
            from: .init(minutes: 15 * Int.random(in: 0..<96, using: &dice)),
            to: .init(minutes: 15 * Int.random(in: 0..<96, using: &dice)))),
        .deleteDaytime(id), .pause(.chosen, until: now + 90_000), .resume,
      ]
      let isApp = Int.random(in: 0..<3, using: &dice) == 0
      let stops = !isApp && Int.random(in: 0..<6, using: &dice) == 0
      let steps = stops ? Int.random(in: 0..<30, using: &dice) : nil
      phone.within { $0.steps = steps }
      for call in calls { await Self.other(on: phone).ask(nil, call, at: now) }
      let who = isApp ? lock : Self.other(on: phone)
      await who.ask(commands[index], isApp ? .app : .tap, at: now)
      await who.isDone()
      phone.within { $0.steps = nil }
      story.append("\(now) \(isApp ? "app" : "other") \(String(describing: commands[index]))")
      if lock.status(at: now) == Self.truth(phone, at: now) { continue }
      let status = try await settled(lock, at: now)
      let truth = Self.truth(phone, at: now)
      if status != truth {
        Issue.record("\(status.state), and it's \(truth.state): \(story.suffix(5))")
        return
      }
    }
  }
}
