import Foundation
import Pages
import Promises
import Testing

@testable import SetupPages

/// Setup from the first page to the last, with everything iPhone or someone can answer.
@Suite struct PathTests {
  @Test func withSleepFromHealth() async {
    let phone = await Phone()
    phone.sleeps(.init(23, 40), .init(7))
    await phone.tap("begin")
    #expect(phone.page == .keepsUp)
    await phone.choose("keeps", "losesTrack")
    await phone.choose("keeps", "onlyFreeTime")
    await phone.tap("answered")
    #expect(phone.page == .foundTimes)
    #expect(phone.drawn.says.contains("From your last 28 nights in Apple Health."))
    #expect(phone.drawn.says.contains("Apps lock 30 min before you sleep, at 11:10 pm."))
    await phone.tap("use-found")
    #expect(phone.drawn.says.contains("Choose apps"))
    await phone.tap("choose")
    #expect(phone.page == .offers && phone.hours == nil)
    #expect(phone.asked == [.screenTime, .chooseApps])
    await phone.tap("reminder")
    #expect(phone.asked.last == .notifications && phone.page == .offers)
    await phone.tap("offered")
    #expect(phone.page == .firstPlan)
    await phone.tap("start")
    // Straight home. Nothing else is asked on the way.
    #expect(phone.asked.count == 3 && phone.page == .tonight)
    #expect(phone.hours?.lock == TimeOfDay(23, 10) && phone.hours?.unlock == TimeOfDay(7))
    #expect(phone.snapshot.lock.state == .open)
    #expect(phone.lock.refused.isEmpty)
    #expect(Setup.unfinished(phone.snapshot).isEmpty)
  }

  @Test func withStepsOnly() async {
    let phone = await Phone()
    phone.sleeps(.init(23, 50), .init(7), from: .steps)
    phone.page = .typeTimes
    await phone.tap("health")
    await phone.tap("answered")
    let says = phone.drawn.says
    #expect(says.contains("You probably sleep around these times."))
    #expect(says.contains("Apps lock 30 min before you sleep, at 11:20 pm."))
    #expect(!says.contains { $0.contains("Apple Health") })
    await phone.tap("use-found")
    await phone.chooseApps()
    await phone.tap("start")
    #expect(phone.hours?.lock == TimeOfDay(23, 20))
    // No reminder in this plan, so nothing to ask for.
    #expect(!phone.asked.contains(.notifications) && phone.page != .firstPlan)
  }

  @Test(arguments: [true, false])
  func healthAfterTheirOwnTimes(hasNights: Bool) async {
    let phone = await Phone()
    phone.page = .typeTimes
    await phone.tap("use")
    if hasNights { phone.sleeps(.init(0, 10), .init(7)) }
    phone.page = .typeTimes
    await phone.tap("health")
    await phone.tap("answered")
    // With nothing there, what they typed stays.
    #expect(phone.page == (hasNights ? .foundTimes : .whichApps))
    #expect((phone.own[.setup]?.week == nil) == hasNights)
  }

  @Test(arguments: [true, false])
  func withNothingInHealth(_ allowed: Bool) async {
    let phone = await Phone()
    phone.says[.health] = allowed
    phone.page = .typeTimes
    await phone.tap("health")
    #expect(phone.page == .keepsUp)
    await phone.tap("answered")
    #expect(phone.page == .typeTimes)
    #expect(phone.drawn.says.contains("Apps lock 30 min before you sleep, at 11:00 pm."))
    await phone.put(.step("asleep", 1))
    await phone.tap("use")
    #expect(phone.page == .whichApps)
    await phone.chooseApps()
    #expect(phone.drawn.says.contains("11:05 pm to 7:00 am"))
    await phone.tap("start")
    #expect(phone.hours?.lock == TimeOfDay(23, 5) && phone.lock.refused.isEmpty)
    #expect(phone.snapshot.lock.state == .open)
  }

  @Test func theirOwnTimesWithADifferentWeekend() async {
    let phone = await Phone()
    phone.page = .typeTimes
    await phone.tap("type")
    await phone.tap("weekends")
    #expect(phone.drawn.says.contains("12:30 am") && phone.drawn.says.contains("8:00 am"))
    await phone.tap("use-both")
    await phone.tap("answered")
    #expect(phone.page == .whichApps)
    await phone.chooseApps()
    // The plan holds a weekend to an hour later, so the page says what the lock will do.
    #expect(phone.drawn.says.contains("midnight to 8:00 am"))
    await phone.tap("start")
    let hours = phone.lock.usual()?.byWeekday
    #expect(hours?[5]?.lock == TimeOfDay(23) && hours?[6]?.lock == TimeOfDay(0))
  }

  @Test func sameEveryDayTakesTheWeekendBack() async {
    let phone = await Phone()
    phone.page = .typeTimes
    await phone.tap("weekends")
    await phone.tap("use-both")
    await phone.tap("answered")
    await phone.chooseApps()
    await phone.tap("times")
    await phone.tap("weekends")
    await phone.tap("same")
    phone.page = .typeTimes
    await phone.tap("use")
    #expect(phone.page == .firstPlan && !phone.drawn.says.contains("Friday and Saturday"))
    await phone.tap("start")
    #expect(phone.lock.usual()?.byWeekday[6]?.lock == TimeOfDay(23))
  }

  @Test func screenTimeRefused() async {
    let phone = await Phone()
    phone.sleeps(.init(23, 40), .init(7))
    phone.says[.screenTime] = false
    phone.page = .whichApps
    await phone.tap("choose")
    #expect(phone.page == .noAccess && phone.asked == [.screenTime])
    await phone.tap("choose")
    #expect(phone.page == .noAccess)
    await phone.tap("no-lock")
    // No lock to be reminded of, and no early lock to make room with.
    #expect(phone.rows.map(\.id) == ["alarm", "lastNight"])
    await phone.pastOffers()
    let says = phone.drawn.says
    #expect(says.contains("Nothing locks yet") && says.contains("Start without locking"))
    #expect(!says.contains { $0.contains("lock at") || $0.contains("apps lock") })
    await phone.tap("start")
    #expect(phone.page != .firstPlan && !phone.asked.contains(.notifications))
    #expect(!phone.snapshot.lock.isPaused)
  }

  @Test func screenTimeRefusedAndThenGiven() async {
    let phone = await Phone()
    phone.sleeps(.init(23, 40), .init(7))
    phone.says[.screenTime] = false
    phone.page = .whichApps
    await phone.tap("choose")
    phone.says[.screenTime] = true
    await phone.tap("choose")
    #expect(phone.page == .whichApps && !phone.asked.contains(.chooseApps))
    await phone.chooseApps()
    #expect(phone.page == .firstPlan && phone.drawn.says.contains("6 apps lock"))
  }

  @Test(arguments: [true, false])
  func noAppsChosen(_ closedTheList: Bool) async {
    let phone = await Phone()
    phone.sleeps(.init(23, 40), .init(7))
    phone.says[.chooseApps] = !closedTheList
    phone.chooses = 0
    phone.page = .whichApps
    #expect(!phone.drawn.says.contains("Continue without locking"))
    await phone.tap("choose")
    // The page stands there, and there's a way on without any.
    #expect((phone.page == .whichApps) == closedTheList)
    if closedTheList { await phone.tap("no-lock") }
    await phone.pastOffers()
    #expect(phone.drawn.says.contains("You haven’t chosen any apps."))
    // They change their mind on the same page.
    phone.says[.chooseApps] = true
    phone.chooses = 1
    await phone.chooseApps()
    #expect(phone.page == .firstPlan && phone.drawn.says.contains("1 app locks"))
  }

  @Test func notificationsRefused() async {
    let phone = await Phone()
    phone.says[.notifications] = false
    phone.sleeps(.init(23, 40), .init(7))
    phone.page = .keepsUp
    await phone.choose("keeps", "losesTrack")
    await phone.tap("answered")
    await phone.tap("use-found")
    await phone.chooseApps(turningOn: [.reminder])
    // Nothing on the plan promises what iPhone won't show.
    #expect(!phone.rows.contains { $0.id == "reminder" })
    await phone.tap("start")
    #expect(phone.page == .tonight && phone.hours != nil)
    #expect(phone.asked.filter { $0 == .notifications }.count == 1)
  }

  /// Someone with no times and trouble sleeping says when apps lock, and never when they sleep.
  @Test func lockTimesAloneForWhoeverLeavesTheirSleepAlone() async {
    let phone = await Phone()
    phone.page = .keepsUp
    await phone.choose("keeps", "troubleSleeping")
    await phone.tap("answered")
    await phone.tap("often-often")
    #expect(phone.page == .notTreated)
    await phone.tap("cbt-i")
    await phone.tap("go-on")
    #expect(phone.page == .lockTimes)
    await phone.put(.step("lock", -1))
    #expect(phone.drawn.says.contains("10:55 pm"))
    #expect(!phone.drawn.says.contains { $0.lowercased().contains("sleep") })
    await phone.tap("weekends")
    await phone.put(.step("weekend-lock", 1))
    await phone.tap("use")
    await phone.chooseApps()
    #expect(phone.drawn.says.contains("10:55 pm to 7:00 am"))
    #expect(!phone.drawn.says.contains("Your day"))
    await phone.tap("start")
    #expect(phone.hours?.lock == TimeOfDay(22, 55) && phone.lock.refused.isEmpty)
  }

  /// A bed time from before "just the lock" would have set another lock than the one they chose.
  @Test func theLockTimeTheyChooseIsTheOneTheyGet() async {
    let phone = await Phone()
    phone.page = .typeTimes
    phone.state.kept.answered = true
    phone.state.kept.keepsUp = [.cantStopThinking]
    await phone.carryOut(
      .plan(.told(question: "keepsUp", answers: ["cantStopThinking"])))
    await phone.tap("use")
    #expect(phone.page == .intoBed)
    await phone.put(.step("bed", -1))
    await phone.tap("bed-set")
    await phone.chooseApps()
    #expect(phone.drawn.says.contains("10:25 pm to 7:00 am"))
    phone.page = .justTheLock
    await phone.tap("just-lock")
    phone.page = .firstPlan
    await phone.tap("times")
    #expect(phone.page == .lockTimes && phone.drawn.says.contains("11:00 pm"))
    await phone.tap("use")
    await phone.tap("start")
    #expect(phone.hours?.lock == TimeOfDay(23))
  }

  @Test func eachLineHasASwitchAndKeepsItsPlace() async {
    let phone = await Phone()
    phone.sleeps(.init(23, 40), .init(7))
    phone.page = .keepsUp
    await phone.choose("keeps", "losesTrack")
    await phone.choose("keeps", "onlyFreeTime")
    await phone.tap("answered")
    await phone.tap("use-found")
    await phone.chooseApps(turningOn: [.reminder])
    let before = phone.rows
    #expect(before.map(\.id) == ["goOutside", "freeTime", "dimLights", "reminder"])
    await phone.put(.toggle("freeTime", false))
    #expect(phone.rows.map(\.id) == before.map(\.id) && phone.rows[1].end == .toggle(false))
    #expect(phone.rows[1].time == before[1].time)
    #expect(phone.snapshot.plan?.line(.freeTime) == nil)
    await phone.put(.toggle("freeTime", true))
    #expect(phone.rows == before)
  }
}

extension Phone {
  var rows: [Row] {
    drawn.parts.flatMap { if case .rows(let rows) = $0 { rows } else { [Row]() } }
      .filter { $0.id != "times" }
  }
}
