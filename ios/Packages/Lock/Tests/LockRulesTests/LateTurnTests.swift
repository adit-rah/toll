import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// iPhone suspends the app while it waits for the lock's file, or another program has the file for long.
/// Then the app goes on hours later, and what it was asked is from before.
///
/// Suspended a moment later, with the file already its own and the clock read, it still goes on with the
/// time it read. Nothing here says otherwise: that needs another way of taking turns.
@Suite(.serialized) struct LateTurnTests {
  private struct Night {
    let phone: CountedPhone
    let monitor: LockHere
    let turn = OneAtATime()
    let gate = Gate()
    /// 2 pm. Apps lock at 11:10 pm, and unlock at 7 am.
    let day: Date
    var evening: Date { day + 8 * 3600 + 1200 }
    var night: Date { day + 9 * 3600 + 2400 }
    var morning: Date { day + 18 * 3600 }

    init() async throws {
      (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
      monitor = phone.program(turn, isApp: false)
      await monitor.ask(nil, .place, at: set(day))
    }
    var isShut: Bool { phone.within { !$0.shields.isEmpty } }
    /// How often "It's urgent" was used in the last night written down.
    var uses: Int { monitor.book.note?.urgent ?? 0 }
    var status: LockStatus {
      phone.within { LockRun($0 as FakePhone, in: .current).status(at: $0.now) }
    }
    @discardableResult func set(_ now: Date) -> Date {
      phone.within { $0.now = now }
      return now
    }
    /// The phone is in use until then, and only iPhone's timers wake the lock.
    func use(to end: Date) async {
      while phone.within({ $0.now }) < end {
        let now = set(min(end, phone.within { $0.now } + 60))
        for call in phone.within({ $0.calls(at: now) }) { await monitor.ask(nil, call, at: now) }
      }
    }
    /// The app asks at the one time, and gets its turn at the other.
    func ask(_ command: LockCommand?, at tapped: Date, turnAt later: Date) async -> LockAnswer? {
      await use(to: tapped)
      let app = phone.program(turn, isApp: true) { [gate] in gate.pass() }
      let asked = Task { await app.ask(command, at: tapped) }
      #expect(await gate.isReached())
      await use(to: later)
      gate.open()
      let answer = await asked.value
      await app.isDone()
      return answer
    }
  }

  private static let later = UsualHours(every: .init(lock: .init(23, 10), unlock: .init(8)))
  private static let moments: [LockCommand?] = [
    nil, .lockNow(from: .app), .lockAgain, .keepLocked, .imUp, .skipTonight, .useUsualTonight,
    .undo(from: .app), .unlock(.urgent), .unlock(.fiveMinutes), .unlockForHelp, .setUsual(later),
    .setRules(NightRules(unlocksAWeek: 5)),
  ]

  /// From the afternoon or the evening into the night, and from the night into the morning.
  @Test(arguments: moments.indices, 0..<3) func nothingOldLocksOrOpens(index: Int, way: Int)
    async throws
  {
    let all = try await Night()
    let command = Self.moments[index]
    let (from, to) = [
      (all.day, all.night), (all.evening, all.night), (all.night, all.morning),
    ][way]
    let isNight = way < 2
    let answer = await all.ask(command, at: from, turnAt: to)
    #expect(all.isShut == isNight && all.status.isLocked == isNight, "\(all.status)")
    let isSetting = command == .setUsual(Self.later) || index == Self.moments.count - 1
    if isSetting {
      #expect(answer?.refusal == nil)
    } else if command == .imUp, way == 2 {
      // Their night was over by itself.
      #expect(answer?.refusal == .notLocked)
    } else if let command, command != .undo(from: .app) {
      #expect(answer?.refusal == .tooLate, "\(command)")
    }
    // Nobody has set the clock, so the night is as long as before.
    if isNight { #expect(all.status.span?.unlock == all.day + 17 * 3600) }
    await all.use(to: to + 3 * 3600)
    #expect(all.isShut == isNight, "3 hours after")
    await all.use(to: all.day + 86_400 + 9 * 3600 + 2400)
    #expect(all.isShut, "the next night")
  }

  /// A few seconds or minutes late, inside the same lock: they get what's left of what they were promised.
  @Test(arguments: [0, 5, 60, 241, 290, 299, 300, 301, 400])
  func urgentIsFromTheTap(late: TimeInterval) async throws {
    let all = try await Night()
    let answer = await all.ask(.unlock(.urgent), at: all.night, turnAt: all.night + late)
    #expect(all.isShut == (late >= 300) && (answer?.refusal == nil) == (late < 300))
    if late < 240 {
      await all.use(to: all.night + 240)
      #expect(!all.isShut)
    }
    await all.use(to: all.night + 420)
    #expect(all.isShut, "locked again")
  }

  @Test(arguments: [0, 30, 200, 355, 360, 500])
  func fiveMinutesAreFromTheTap(late: TimeInterval) async throws {
    let all = try await Night()
    let answer = await all.ask(.unlock(.fiveMinutes), at: all.night, turnAt: all.night + late)
    #expect((answer?.refusal == nil) == (late < 360))
    #expect(all.isShut == (late < 60 || late >= 360))
    await all.use(to: all.night + 600)
    #expect(all.isShut, "locked again")
  }

  enum Held: CaseIterable { case app, everyone }

  /// The app opened apps by itself after a second. The lock gets to the same tap later: it's one use, and
  /// opens nothing anew. While `everyone` waits for the file, the monitor sees none of it before that.
  @Test(arguments: Held.allCases, [2.0, 10, 200, 299, 301, 400, 4000])
  func aBareWayOutIsOneUse(held: Held, late: TimeInterval) async throws {
    let all = try await Night()
    let tapped = all.night + 0.4
    await all.use(to: tapped)
    let app = all.phone.program(all.turn, isApp: true) { [gate = all.gate] in gate.pass() }
    let asked = Task { await app.ask(.unlock(.urgent), at: tapped) }
    #expect(await all.gate.isReached())
    all.set(tapped + 1)
    let end = BareWayOut(all.phone, wait: { _ in }).open(at: tapped, in: .current).locksAgain
    #expect(end != nil && !all.isShut)
    let later = tapped + late
    if held == .app { await all.use(to: later) } else { all.set(later) }
    all.gate.open()
    let answer = await asked.value
    #expect(all.isShut == (late >= 300) && all.uses == 1, "\(all.uses) uses")
    #expect((answer?.refusal == nil) == (late < 300))
    await all.use(to: max(later, tapped + 420))
    #expect(all.isShut && all.uses == 1, "\(all.uses) uses")
    await all.use(to: later + 1800)
    #expect(all.isShut && all.uses == 1, "\(all.uses) uses")
  }

  /// The same, and they locked apps again themselves before the lock got to it. The next tap is another use.
  @Test func lockedAgainAfterABareWayOut() async throws {
    let all = try await Night()
    let tapped = all.night
    await all.use(to: tapped)
    let app = all.phone.program(all.turn, isApp: true) { [gate = all.gate] in gate.pass() }
    let asked = Task { await app.ask(.unlock(.urgent), at: tapped) }
    #expect(await all.gate.isReached())
    _ = BareWayOut(all.phone, wait: { _ in }).open(at: tapped, in: .current)
    await all.monitor.ask(.lockAgain, .tap, at: all.set(tapped + 4))
    #expect(all.isShut)
    all.set(tapped + 6)
    all.gate.open()
    #expect(await asked.value?.refusal == .tooLate)
    #expect(all.isShut)
    await app.ask(.unlock(.urgent), at: all.set(tapped + 20))
    #expect(!all.isShut)
    await all.use(to: tapped + 420)
    #expect(all.isShut)
  }

  /// "I'm up" at 6:40, heard at 6:50 or after the unlock time. It never ends the next night.
  @Test(arguments: [600.0, 3000, 59_340, 59_460])
  func upIsHeardLate(late: TimeInterval) async throws {
    let all = try await Night()
    let tapped = all.day + 16 * 3600 + 2400
    let answer = await all.ask(.imUp, at: tapped, turnAt: tapped + late)
    let isNextNight = tapped + late > all.day + 86_400 + 9 * 3600 + 600
    #expect(all.isShut == isNextNight)
    if late == 600 { #expect(answer?.refusal == nil) }
    #expect((answer?.refusal == .tooLate) == isNextNight)
  }

  /// Apps were locked by hand while "It's urgent" and "Undo" waited behind that. Both are about that lock.
  @Test(arguments: [LockCommand.unlock(.urgent), .undo(from: .app)])
  func whatFollowsALockByHand(command: LockCommand) async throws {
    let all = try await Night()
    await all.use(to: all.evening)
    let app = all.phone.program(all.turn, isApp: true)
    await app.ask(.lockNow(from: .app), at: all.set(all.evening + 12))
    #expect(all.isShut)
    let answer = await all.ask(command, at: all.evening + 1, turnAt: all.evening + 40)
    #expect(answer?.refusal == nil && !all.isShut, "\(String(describing: answer?.refusal))")
  }

  /// The tap was heard by one program, and the lock began while it waited.
  @Test func urgentAcrossTheLockTime() async throws {
    let all = try await Night()
    let start = all.day + 9 * 3600 + 600
    let answer = await all.ask(.unlock(.urgent), at: start - 30, turnAt: start + 60)
    #expect(answer?.refusal == nil && !all.isShut)
    await all.use(to: start + 420)
    #expect(all.isShut)
  }

  /// At home at 10:20 pm, and out by 11. The older word doesn't replace the newer one.
  @Test func whereTheyWereIsFromThen() async throws {
    let lived = try Lived.setUp()
    let home = SavedPlace(
      id: UUID(), name: "", latitude: 0, longitude: 0, meters: 1, isHome: true)
    lived.send(.savePlace(home))
    func hear(_ isInside: Bool, asked: Date) {
      lived.phone.places = [home.id: isInside]
      LockRun(lived.phone, in: lived.calendar, asked: asked).wake(.place, id: UUID(), at: lived.now)
      lived.phone.places = [:]
    }
    try lived.go(7, 23)
    hear(false, asked: lived.now - 60)
    hear(true, asked: lived.now - 2400)
    #expect(lived.book.isAway(from: home.id, at: lived.now))
    hear(true, asked: lived.now)
    #expect(!lived.book.isAway(from: home.id, at: lived.now))
  }
}
