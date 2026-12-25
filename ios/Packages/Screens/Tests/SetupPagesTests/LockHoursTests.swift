import Foundation
import Promises
import Testing
import Words

@testable import LockRules
@testable import SetupPages

/// For whoever sets the lock's own times: they reach the lock as chosen, and say nothing about sleep.
@Suite struct LockHoursTests {
  private static func to(_ ticks: [KeptUpBy], often: String? = nil, nights: Bool = false) async
    -> Phone
  {
    let phone = await Phone()
    if nights { phone.sleeps(.init(23, 40), .init(7)) }
    phone.page = .keepsUp
    for tick in ticks { await phone.choose("keeps", tick.rawValue) }
    await phone.tap("answered")
    if let often { await phone.choose("often", often) }
    return phone
  }

  private static func isSleep(_ command: AppCommand) -> Bool {
    if case .plan(.usualTimes) = command { true } else { false }
  }

  @Test(
    arguments: [[KeptUpBy.scheduleChanges], [.scheduleChanges, .cantStopThinking]], [true, false])
  func everyNightCanHaveItsOwn(_ ticks: [KeptUpBy], nights: Bool) async {
    let phone = await Self.to(ticks, nights: nights)
    #expect(phone.page == .lockDays)
    #expect(phone.rows.map(\.name.text).first == "Sunday" && phone.rows.count == 7)
    await phone.tap("evening-3")
    #expect(phone.page == .lockDay && phone.drawn.title?.text == "Tuesday")
    for _ in 0..<12 { await phone.put(.step("lock", -1)) }
    await phone.tap("back")
    phone.page = .lockDays
    await phone.tap("evening-6")
    for _ in 0..<36 { await phone.put(.step("lock", 1)) }
    for _ in 0..<36 { await phone.put(.step("unlock", 1)) }
    phone.page = .lockDays
    await phone.tap("use")
    await phone.tap("choose")
    #expect(phone.page == .firstPlan)
    let usual: TimeOfDay = nights ? .init(23, 10) : .init(23)
    #expect(phone.drawn.says.contains("6 apps lock") && phone.drawn.says.contains("Tuesday"))
    // No time beside a line that moves from night to night.
    let around = phone.rows.filter { if case .toggle = $0.end { true } else { false } }
    #expect(around.allSatisfy { $0.time == nil })
    await phone.tap("start")
    let hours = phone.lock.usual()?.byWeekday
    #expect(hours?[2]?.lock == usual && hours?[3]?.lock == usual.adding(-60))
    // Three hours later and no less, unlike a weekend that follows sleep.
    #expect(hours?[6]?.lock == usual.adding(180) && hours?[6]?.unlock == TimeOfDay(10))
    #expect(hours?[7]?.lock == usual)
    #expect(!phone.sent.contains(where: Self.isSleep) && phone.lock.refused.isEmpty)
    await SafetyTests.health(phone, "no")
    #expect(await phone.live(30).allSatisfy { !$0.locksEarlier })
  }

  /// A weekend chosen far later is the one they get, also with trouble sleeping.
  @Test(arguments: ["less", "often"])
  func aChosenWeekendIsNotHeldToAnHour(often: String) async {
    let phone = await Self.to([.troubleSleeping], often: often)
    if phone.page == .notTreated { await phone.tap("go-on") }
    #expect(phone.page == .lockTimes)
    await phone.choose("weekends", "differ")
    for _ in 0..<12 { await phone.put(.step("weekend-lock", 1)) }
    await phone.tap("use")
    await phone.tap("choose")
    #expect(phone.drawn.says.contains("1:00 am to 9:00 am"))
    await phone.tap("start")
    #expect(phone.lock.usual()?.byWeekday[6]?.lock == TimeOfDay(1))
    #expect(phone.lock.usual()?.byWeekday[4]?.lock == TimeOfDay(23))
    #expect(!phone.sent.contains(where: Self.isSleep))
    #expect(phone.snapshot.facts.value(.asleep, at: phone.now) == nil)
  }

  /// Typed as sleep before they said it, those times stay theirs, and only the lock's are sent.
  @Test func sleepTimesTypedFirstBecomeLockTimes() async {
    let phone = await Phone()
    phone.page = .typeTimes
    await phone.tap("use")
    await phone.choose("keeps", "troubleSleeping")
    await phone.tap("answered")
    await phone.choose("often", "less")
    await phone.tap("choose")
    #expect(phone.page == .firstPlan && phone.drawn.says.contains("11:00 pm to 7:00 am"))
    #expect(!phone.sent.contains(where: Self.isSleep))
    // Taken back, the plan may use them.
    phone.page = .keepsUp
    await phone.choose("keeps", "troubleSleeping")
    await phone.tap("answered")
    #expect(phone.sent.contains(where: Self.isSleep) && phone.own[.setup]?.sentLocks == false)
    #expect(phone.snapshot.facts.value(.asleep, at: phone.now) == TimeOfDay(23, 30))
  }

  @Test func aLockInTheDayIsAskedAbout() async {
    let phone = await Self.to([.scheduleChanges])
    await phone.tap("evening-2")
    phone.state.dayDraft?.byWeekday[2] = nil
    var hours = UsualHours(every: .init(lock: .init(23), unlock: .init(7)))
    hours.byWeekday[2] = .init(lock: .init(8, 30), unlock: .init(16))
    phone.state.dayDraft = hours
    phone.page = .lockDays
    await phone.tap("use")
    await phone.tap("choose")
    #expect(phone.page == .daySleep)
    await phone.choose("day", "no")
    #expect(phone.page == .lockDays)
    await phone.tap("use")
    await phone.choose("day", "yes")
    #expect(phone.page == .firstPlan)
    #expect(phone.lock.usual()?.byWeekday[2]?.lock == TimeOfDay(8, 30))
  }

  /// A night changed in Settings since is where this page starts, and the others stay.
  @Test func afterSetupThePageShowsWhatTheLockHas() async {
    let phone = await Self.to([.scheduleChanges])
    await phone.tap("use")
    await phone.tap("choose")
    await phone.tap("start")
    var hours = UsualHours(every: .init(lock: .init(22), unlock: .init(6)))
    hours.byWeekday[4] = .init(lock: .init(1), unlock: .init(8))
    await phone.carryOut(.lock(.setUsual(hours)))
    phone.page = .lockDays
    phone.state = Setup.start(.lockDays, phone.snapshot)
    #expect(phone.rows[3].end == .opens(Phrase("1:00\u{a0}am to 8:00\u{a0}am")))
    await phone.tap("evening-1")
    await phone.put(.step("lock", 1))
    phone.page = .lockDays
    await phone.tap("use")
    let after = phone.lock.usual()?.byWeekday
    #expect(after?[1]?.lock == TimeOfDay(22, 5) && after?[2]?.lock == TimeOfDay(22))
    #expect(after?[4]?.lock == TimeOfDay(1))
  }

  @Test func leavingHalfwayKeepsEveryNight() async {
    let phone = await Self.to([.scheduleChanges])
    await phone.tap("evening-3")
    await phone.put(.step("lock", -1))
    phone.page = .lockDays
    await phone.tap("use")
    phone.go(8, 12)
    phone.reopen()
    #expect(phone.page == .whichApps)
    #expect(phone.own[.setup]?.locks?.byWeekday[3]?.lock == TimeOfDay(22, 55))
  }

  /// The lock refuses a fourth, so the page stops there and says so.
  @Test func aFourthTimeCannotBeUsed() async {
    #expect(Numbers.lockPatterns == LockNumbers.nightPatterns)
    let phone = await Self.to([.scheduleChanges])
    for evening in 1...3 {
      phone.page = .lockDays
      #expect(phone.drawn.main?.enabled == true)
      await phone.tap("evening-\(evening)")
      await phone.put(.step("lock", -evening))
    }
    phone.page = .lockDays
    #expect(phone.drawn.main?.enabled == false)
    #expect(
      phone.drawn.says.contains(
        "iPhone can keep 3 different lock times. Make some nights the same."))
    await phone.tap("use")
    #expect(phone.page == .lockDays && phone.sent.allSatisfy { !$0.isLock })
    await phone.tap("evening-3")
    await phone.put(.step("lock", 1))
    phone.page = .lockDays
    await phone.tap("use")
    #expect(phone.page == .whichApps)
  }
}

extension AppCommand {
  var isLock: Bool { if case .lock = self { true } else { false } }
}
