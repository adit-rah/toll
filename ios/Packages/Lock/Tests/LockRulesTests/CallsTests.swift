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
    await lock.ask(nil, at: now)
    _ = phone.since()
    return (phone, lock, now)
  }
  static func at(_ day: Int, _ hour: Int, _ minute: Int = 0) throws -> Date {
    try #require(
      Calendar.current.date(
        from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)))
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
    now = try Self.at(8, 5, 30)
    await ask("imUp", .imUp)
    await ask("deleteEverything", .deleteEverything)
  }
}
