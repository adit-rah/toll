import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// How often each command and each look goes to Screen Time, which is another program and slow.
/// `CALLS=1` prints them all.
struct CallsTests {
  static let night = UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))

  /// At 2 pm on a Monday, with everything chosen and nothing locked.
  static func setUp() async throws -> (CountedPhone, LockHere, Date) {
    let phone = CountedPhone()
    let lock = phone.here
    let now = try at(7, 14)
    phone.within { $0.now = now }
    await lock.begin(with: LockStart(usual: nil, apps: AppChoice()), at: now)
    await lock.ask(.choose(AppChoice(data: Data([1]), count: 6)), at: now)
    await lock.ask(.setUsual(night), at: now)
    await lock.isDone()
    await lock.ask(nil, at: now)
    _ = phone.since()
    return (phone, lock, now)
  }
  static func at(_ day: Int, _ hour: Int, _ minute: Int = 0) throws -> Date {
    try #require(
      Calendar.current.date(
        from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)))
  }

  /// Nothing is locked, so there's one shield to ask about and none to open.
  @Test func aChangeAsksLittleOfScreenTime() async throws {
    let (phone, lock, now) = try await Self.setUp()
    let same: [LockCommand] = [
      .choose(AppChoice(data: Data([2]), count: 6)), .refresh(AppChoice(data: Data([3]), count: 6)),
      .setUsual(Self.night), .setRules(NightRules(unlocksAWeek: 2)), .pause(.chosen, until: nil),
      .resume, .skipTonight, .useUsualTonight,
    ]
    for (index, command) in same.enumerated() {
      await lock.ask(command, at: now + Double(index))
      let calls = phone.since()
      #expect(calls.toScreenTime <= 2, "\(command): \(calls)")
    }
    await lock.ask(
      .setUsual(UsualHours(every: .init(lock: .init(22, 10), unlock: .init(6)))), at: now + 20)
    await lock.isDone()
    // The answer, and the look after it.
    let calls = phone.since()
    #expect(calls.starts == 2 && calls.stops == 1 && calls.toScreenTime == 7, "\(calls)")
  }

  /// Without Screen Time there's nothing to lock with, and a simulator never has it.
  @Test(arguments: [Access.notAsked, .off]) func withoutAccessItAsksAsLittle(access: Access)
    async throws
  {
    let phone = CountedPhone()
    phone.within { $0.access = access }
    let lock = phone.here
    let now = try Self.at(7, 14)
    await lock.begin(with: LockStart(usual: nil, apps: AppChoice()), at: now)
    await lock.ask(nil, at: now)
    let all: [LockCommand] = [
      .setRules(NightRules(unlocksAWeek: 2)), .pause(.chosen, until: nil), .setUsual(Self.night),
      .refresh(AppChoice(data: Data([3]), count: 6)), .resume,
    ]
    for (index, command) in all.enumerated() {
      await lock.isDone()
      _ = phone.since()
      await lock.ask(command, at: now + Double(index))
      await lock.isDone()
      let calls = phone.since()
      #expect(calls.opens == 0 && calls.asks <= 2, "\(command): \(calls)")
    }
    // After all of them: the phone is asked behind a page, and that would count as the next command's.
    for (index, command) in all.enumerated() {
      await lock.ask(command, at: now + 10 + Double(index))
      let page = phone.here { for _ in 0..<13 { _ = lock.status(at: now + 10 + Double(index)) } }
      #expect(page.toScreenTime == 0, "\(command): \(page)")
    }
  }

  /// The monitor's calls with nothing locked. Only the ones after an unlock time look for strays, once.
  @Test func aTimersCallWithNothingLocked() async throws {
    let (phone, lock, now) = try await Self.setUp()
    for (name, opens) in [("night.2310-0700", 0), ("check.0701-1201", 19), ("midday", 19)] {
      await lock.ask(nil, .timer(name, isStart: false), at: now + 60)
      let calls = phone.since()
      #expect(calls.opens == opens && calls.asks == 1 && calls.shuts == 0, "\(name): \(calls)")
    }
  }

  /// One shield that nobody wrote down is opened by the next timer, and as the app opens.
  @Test(arguments: [LockWake.app, .timer("midday", isStart: true)])
  func aStrayShieldIsOpened(wake: LockWake) async throws {
    let (phone, lock, now) = try await Self.setUp()
    phone.within { $0.shields["lock.7"] = AppChoice(data: Data([1]), count: 1) }
    let opened = wake == .app ? phone.here : lock
    await opened.ask(nil, wake, at: now + 60)
    #expect(phone.within { $0.shields.isEmpty })
  }

  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp])
  func aWayOutOpensStraysToo(command: LockCommand) async throws {
    let (phone, lock, now) = try await Self.setUp()
    await lock.ask(.lockNow(from: .app), at: now + 8 * 3600)
    phone.within { $0.shields["lock.7"] = AppChoice(data: Data([1]), count: 1) }
    await lock.ask(command, at: now + 8 * 3600 + 60)
    #expect(phone.within { $0.shields.isEmpty })
  }

  /// What was written last before a restart can be lost, and with it that anything was shut.
  @Test func aRestartOpensWhatNobodyWroteDown() async throws {
    let lived = Lived(onIPhone: true)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.phone.ticks = Ticks(boot: "0", seconds: 0)
    lived.ask(nil)
    let phone = try #require(lived.phone as? MadeUpIPhone)
    phone.shields["lock.3"] = AppChoice(data: Data([1]), count: 1)
    lived.phone.ticks = Ticks(boot: "1", seconds: 0)
    lived.send(.setRules(NightRules(unlocksAWeek: 2)))
    #expect(phone.shields.isEmpty)
  }

  @Test(.enabled(if: ProcessInfo.processInfo.environment["CALLS"] != nil))
  func everyCommand() async throws {
    let (phone, lock, day) = try await Self.setUp()
    var now = day
    func say(_ what: String) { print("CALLS \(what): \(phone.since())") }
    func ask(_ what: String, _ command: LockCommand?) async {
      now += 5
      let answer = await lock.ask(command, at: now)
      if let refusal = answer?.refusal { print("CALLS refused \(refusal)") }
      say(what)
      await lock.isDone()
      print("CALLS   and after the answer: \(phone.since())")
    }
    func look(_ what: String) {
      _ = lock.status(at: now)
      say("status, \(what)")
    }
    let new = CountedPhone()
    let first = new.here
    _ = first.isFirstTime
    print("CALLS new phone, isFirstTime: \(new.since())")
    await first.begin(with: LockStart(usual: nil, apps: AppChoice()), at: now)
    print("CALLS new phone, begin: \(new.since())")
    await first.ask(.choose(AppChoice(data: Data([1]), count: 6)), at: now)
    print("CALLS new phone, choose: \(new.since())")
    await first.ask(.setUsual(Self.night), at: now)
    print("CALLS new phone, setUsual: \(new.since())")
    await first.isDone()
    print("CALLS new phone, after the answer: \(new.since())")

    look("nothing locked")
    _ = lock.notes()
    say("notes")
    _ = lock.would(.lockNow(from: .app), at: now)
    say("would")
    await ask("look, nothing locked", nil)
    await ask("choose", .choose(AppChoice(data: Data([2]), count: 6)))
    await ask("refresh", .refresh(AppChoice(data: Data([3]), count: 6)))
    await ask("setUsual, the same", .setUsual(Self.night))
    await ask(
      "setUsual, other hours",
      .setUsual(UsualHours(every: .init(lock: .init(22, 10), unlock: .init(6)))))
    await ask("setRules", .setRules(NightRules(unlocksAWeek: 2)))
    let id = UUID()
    await ask(
      "saveDaytime",
      .saveDaytime(
        DaytimeLock(id: id, name: "", weekdays: Set(1...7), from: .init(16), to: .init(17))))
    await ask("deleteDaytime", .deleteDaytime(id))
    await ask(
      "savePlace",
      .savePlace(
        SavedPlace(id: id, name: "", latitude: 0, longitude: 0, meters: 1, isHome: true)))
    await ask("pause", .pause(.chosen, until: nil))
    await ask("resume", .resume)
    await ask("skipTonight", .skipTonight)
    await ask("useUsualTonight", .useUsualTonight)
    now = try Self.at(7, 21)
    await ask("lockNow", .lockNow(from: .app))
    look("locked")
    await ask("look, locked", nil)
    await ask("unlock, 5 minutes", .unlock(.fiveMinutes))
    await ask("unlock, urgent", .unlock(.urgent))
    look("unlocked")
    await ask("lockAgain", .lockAgain)
    await ask("unlockForHelp", .unlockForHelp)
    await ask("lockAgain", .lockAgain)
    now = try Self.at(8, 6, 30)
    await ask("imUp", .imUp)
    await ask("deleteEverything", .deleteEverything)
  }
}
