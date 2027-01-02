import Foundation
import Promises
import Testing

@testable import SetupPages

/// Nothing locks before someone taps "Start", and then it locks when the page said it would.
@Suite struct StartTests {
  /// Everything as far as the plan, from Health or from their own times.
  static func atThePlan(
    typed: Bool, asleep: TimeOfDay = .init(23, 40), awake: TimeOfDay = .init(7),
    zone: String = "America/Toronto", day: Int = 6, _ hour: Int, _ minute: Int = 0
  ) async -> Phone {
    let phone = await Phone(zone, day: day, hour, minute)
    if typed {
      phone.state.kept.week = SleepTimes(asleep: asleep, awake: awake)
    } else {
      phone.sleeps(asleep, awake)
    }
    phone.page = .keepsUp
    await phone.tap("answered")
    if phone.page == .foundTimes { await phone.tap("use-found") }
    await phone.chooseApps()
    return phone
  }

  @Test(arguments: [true, false], [23, 1])
  func leavingBeforeStartLocksNothing(typed: Bool, hour: Int) async {
    let phone = await Self.atThePlan(typed: typed, hour, 30)
    #expect(phone.page == .firstPlan)
    for hours in 0..<48 {
      let later = phone.now.addingTimeInterval(Double(hours) * 3600)
      #expect(!phone.lock.status(at: later).isNight)
    }
  }

  @Test(arguments: [true, false])
  func afterTheLockTimeItAsks(typed: Bool) async {
    let phone = await Self.atThePlan(typed: typed, 23, 30)
    await phone.tap("start")
    #expect(phone.page == .pastLock)
    let page = phone.drawn
    #expect(page.title?.text == "Lock now, or start tomorrow?")
    #expect(
      page.says == [
        "Lock now, or start tomorrow?", "It’s past 11:10 pm, your lock time.",
        "Lock now until 7:00 am", "Start tomorrow at 11:10 pm",
      ])
    #expect(!phone.snapshot.lock.isNight)
  }

  @Test(arguments: [true, false])
  func lockNow(typed: Bool) async {
    let phone = await Self.atThePlan(typed: typed, 23, 30)
    await phone.tap("start")
    await phone.tap("lock-now")
    #expect(phone.snapshot.lock.isLocked && phone.page == .goodnight)
    #expect(phone.snapshot.clock(phone.snapshot.lock.span!.unlock) == TimeOfDay(7))
    #expect(!phone.asked.contains(.notifications) && phone.lock.refused.isEmpty)
  }

  /// The day is said unless it's today, also for tomorrow morning.
  @Test func theButtonSaysTheTrueDay() async {
    let cases: [(TimeOfDay, TimeOfDay, Int, String)] = [
      (.init(11), .init(18), 13, "Start tomorrow at 10:30 am"),
      (.init(6, 30), .init(14), 12, "Start tomorrow at 6:00 am"),
      (.init(23, 40), .init(7), 1, "Start at 11:10 pm"),
      (.init(23, 40), .init(7), 23, "Start tomorrow at 11:10 pm"),
      (.init(0, 30), .init(8), 2, "Start at midnight"),
    ]
    for (asleep, awake, hour, label) in cases {
      let phone = await BreakerTests.typed(asleep, awake, at: hour == 23 ? 19 : hour)
      await BreakerTests.toPlan(phone)
      if hour == 23 { phone.go(6, 23, 30) }
      await phone.tap("start")
      #expect(phone.drawn.says.contains(label), "\(phone.drawn.says)")
    }
  }

  @Test(arguments: [true, false], [23, 1, 5])
  func startTomorrow(typed: Bool, hour: Int) async {
    let phone = await Self.atThePlan(typed: typed, day: 7, hour, 30)
    await phone.tap("start")
    let before = phone.lock.sent.count
    await phone.tap("tomorrow")
    #expect(phone.page == .tonight && phone.lock.refused.isEmpty)
    #expect(phone.lock.sent.count > before)
    // Not a moment of it until the next evening.
    let morning = Phone.date(hour == 23 ? 8 : 7, 23, 9, phone.calendar)
    var at = phone.now
    while at <= morning {
      #expect(!phone.lock.status(at: at).isNight, "\(at)")
      at += 600
    }
    #expect(phone.lock.status(at: morning.addingTimeInterval(120)).isLocked)
  }

  /// With under 3 hours of the night left there's nothing to lock for.
  @Test func nearMorningOnlyTheNextNightIsOffered() async {
    let phone = await Self.atThePlan(typed: true, 4, 1)
    await phone.tap("start")
    #expect(
      phone.drawn.says == ["It’s past 11:10 pm, your lock time.", "Start at 11:10 pm"])
    phone.go(6, 3, 59)
    #expect(phone.drawn.says.contains("Lock now until 7:00 am"))
    // Left open until the day.
    phone.go(6, 9)
    #expect(phone.drawn.says == ["Here’s your plan.", "Start tonight"])
    await phone.tap("start")
    #expect(phone.hours != nil && !phone.snapshot.lock.isPaused)
  }

  /// A lock in the day is refused until they've said they sleep then.
  @Test(arguments: [true, false])
  func whoeverSleepsInTheDayIsAsked(typed: Bool) async {
    let phone = await Self.atThePlan(
      typed: typed, asleep: .init(9), awake: .init(16), zone: "America/Chicago", 20)
    #expect(phone.page == .daySleep)
    #expect(
      phone.drawn.says == [
        "Do you usually sleep in the day?", "Your apps would lock at 8:30 am.", "Yes", "No",
      ])
    await phone.tap("day-yes")
    await phone.pastOffers()
    #expect(phone.page == .firstPlan)
    #expect(phone.drawn.says.contains("8:30 am to 4:00 pm"))
    #expect(!phone.lock.status(at: Phone.date(7, 10, 0, phone.calendar)).isNight)
    await phone.tap("start")
    #expect(phone.hours?.lock == TimeOfDay(8, 30) && phone.lock.refused.isEmpty)
    #expect(phone.lock.status(at: Phone.date(7, 10, 0, phone.calendar)).isLocked)
  }

  @Test func whoeverDoesntCorrectsTheTimes() async {
    let phone = await Self.atThePlan(typed: true, asleep: .init(11), awake: .init(19), 20)
    await phone.tap("day-no")
    #expect(phone.page == .typeTimes && phone.hours == nil)
    await phone.tap("use")
    #expect(phone.page == .daySleep)
  }

  /// The page asks exactly when the plan would refuse, so "Start" never fails in silence.
  @Test func itAsksWheneverThePlanWould() async {
    for minutes in stride(from: 0, to: 1440, by: 30) {
      let asleep = TimeOfDay(minutes: minutes)
      let phone = await Self.atThePlan(typed: true, asleep: asleep, awake: asleep.adding(480), 20)
      let asked = phone.page == .daySleep
      if asked {
        await phone.tap("day-yes")
        await phone.pastOffers()
      }
      await phone.tap("start")
      if phone.page == .pastLock { await phone.tap("tomorrow") }
      #expect(phone.hours?.lock == asleep.adding(-30), "\(asleep)")
      #expect(asked == asleep.adding(-30).isInDay)
      let refuses = await Phone()
      let answer = await refuses.planner.send(
        .usualTimes(asleep: asleep, awake: asleep.adding(480), weekend: false), at: refuses.now)
      #expect((answer == .needsANewTime(.lock)) == asked, "\(asleep)")
      #expect(phone.lock.refused.isEmpty)
    }
  }

  /// Whatever the buttons can reach, the lock takes: 14 hours at most, on a Friday too.
  @Test func everyTimeTheButtonsReachCanLock() async throws {
    var state = Setup.State(kept: SetupKept(), hasTrouble: false)
    let now = await Phone().snapshot
    for _ in 0..<200 { Setup.move("asleep", by: -5, &state, now) }
    Setup.move("weekend-asleep", by: 5, &state, now)
    for _ in 0..<200 { Setup.move("weekend-awake", by: 5, &state, now) }
    let draft = Setup.draft(state, now)
    let weekend = try #require(draft.weekend)
    func minutes(_ times: SleepTimes) -> Int {
      (times.awake.minutes - times.asleep.minutes + 1440) % 1440
    }
    #expect(minutes(draft.week) == 750)
    #expect(minutes(weekend) == 750)
    let phone = await Self.atThePlan(typed: true, asleep: .init(18, 30), awake: .init(7), 12)
    #expect(phone.lock.usual()?.byWeekday[1] != nil)
    let lock = phone.lock.usual()!.byWeekday[1]!
    #expect((lock.unlock.minutes - lock.lock.minutes + 1440) % 1440 + 60 <= 14 * 60)
  }

  /// In Toronto the clocks go forward on March 14, 2027 and back on November 7.
  @Test(arguments: [(3, 13), (3, 14), (11, 6), (11, 7)])
  func onANightTheClocksChange(month: Int, day: Int) async throws {
    let phone = await Phone()
    phone.now = try #require(
      phone.calendar.date(
        from: DateComponents(year: 2027, month: month, day: day, hour: 23, minute: 30)))
    phone.state.kept.week = SleepTimes(asleep: .init(23, 40), awake: .init(7))
    phone.page = .whichApps
    await phone.chooseApps()
    await phone.tap("start")
    #expect(phone.drawn.says.contains("Lock now until 7:00 am"))
    await phone.tap("lock-now")
    let unlock = try #require(phone.snapshot.lock.span?.unlock)
    #expect(phone.snapshot.clock(unlock) == TimeOfDay(7))
  }

  /// Someone who had a lock before setup keeps it: it isn't paused, and nothing is asked twice.
  @Test func aLockThatWasThereIsNeverPaused() async {
    let phone = await Self.atThePlan(typed: true, 19)
    await phone.tap("start")
    phone.own = OwnState()
    #expect(Setup.unfinished(phone.snapshot).isEmpty)
    phone.state = Setup.start(.typeTimes, phone.snapshot)
    phone.page = .typeTimes
    let before = phone.sent.count
    phone.state.kept.answered = true
    phone.state.kept.sawApps = true
    await phone.tap("use")
    let later = phone.sent[before...]
    #expect(!later.contains(.lock(.pause(.chosen, until: nil))))
  }
}
