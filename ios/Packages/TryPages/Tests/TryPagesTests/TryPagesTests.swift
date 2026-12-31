import Alarm
import Foundation
import Promises
import StandIns
import Testing
import TheDay
import Trials

@testable import TryPages

private let stopped: @Sendable () -> Date = { Date(timeIntervalSince1970: 1_800_000_000) }

@Suite struct ScenarioTests {
  @Test func aPageByItself() throws {
    let scenario = try #require(Scenario("page-cant-sleep"))
    #expect(scenario == Scenario(page: PageID("cant-sleep")))
  }

  @Test func aPersonAnHourAndAStateInAnyOrder() throws {
    let one = try #require(Scenario("page-tonight+night-owl+0114+locked"))
    let other = try #require(Scenario("page-tonight+locked+0114+night-owl"))
    #expect(one == other)
    #expect(one.person == "night-owl")
    #expect(one.time == TimeOfDay(1, 14))
    #expect(one.state == .locked)
  }

  @Test(arguments: [
    "page-", "window-roofs", "page-tonight+nobody", "page-tonight+2460", "page-tonight++locked",
    "page-tonight+114", "page-tonight+health-no",
  ])
  func anythingElseIsNot(_ name: String) {
    #expect(Scenario(name) == nil)
  }

  @Test(arguments: People.all.map(\.id))
  func everyPersonCanBeAskedFor(_ id: String) {
    #expect(Scenario("page-tonight+\(id)")?.made.id == id)
  }
}

@MainActor @Suite struct StandInAppTests {
  @Test(arguments: Scenario.State.allCases)
  func everyStateIsWhatTheLockSays(_ state: Scenario.State) {
    var scenario = Scenario(page: .tonight)
    scenario.state = state
    let snapshot = StandInApp(scenario, clock: stopped).snapshot()
    #expect(
      snapshot.lock.state == state.lock(at: snapshot.now, unlocks: snapshot.lock.span?.unlock))
  }

  @Test func theWeekendCanBeAnHourLaterThanTheWeek() throws {
    let app = StandInApp(try #require(Scenario("page-night-lock+later-weekends")), clock: stopped)
    let usual = try #require(app.snapshot().usual)
    let week = try #require(usual.byWeekday[2])
    let friday = try #require(usual.byWeekday[6])
    #expect(friday.lock == week.lock.adding(60))
    #expect(friday.unlock == week.unlock.adding(60))
  }

  @Test func theWaitIsUnderAMinute() throws {
    let app = StandInApp(try #require(Scenario("page-unlock-wait+waiting")), clock: stopped)
    let now = app.snapshot()
    #expect(now.lock.state == .waiting(opens: now.now.addingTimeInterval(38)))
  }

  @Test func onlyNoneLeftHasNoUnlocksLeft() throws {
    for state in Scenario.State.allCases {
      let scenario = try #require(Scenario("page-tonight+\(state.rawValue)"))
      let left = StandInApp(scenario, clock: stopped).snapshot().lock.unlocksLeft
      #expect((left == 0) == (state == .noneLeft), "\(state)")
    }
  }

  @Test(arguments: Scenario.Health.allCases)
  func aHealthAnswerThatCountsAsYesReachesThePage(_ health: Scenario.Health) throws {
    let scenario = try #require(Scenario("page-cant-sleep+night-owl+\(health.rawValue)"))
    let answered = StandInApp(scenario, clock: stopped).snapshot()
    #expect(answered.situation.contains(.healthCaution))
    let not = StandInApp(try #require(Scenario("page-cant-sleep+night-owl")), clock: stopped)
    #expect(!not.snapshot().situation.contains(.healthCaution))
  }

  @Test func onlyAPhoneWithTroubleTellsOfIt() throws {
    let troubled = StandInApp(try #require(Scenario("page-snag+not-saved")), clock: stopped)
    #expect(troubled.snapshot().snagToTell == .notSaved)
    #expect(troubled.snapshot().snag?.events.map(\.what) == [.notSaved])
    let well = StandInApp(try #require(Scenario("page-snag")), clock: stopped).snapshot()
    #expect(well.snagToTell == nil && well.snag == nil)
  }

  @Test func someoneBackAfterMonthsIsOfferedTheOldPlan() throws {
    let back = StandInApp(try #require(Scenario("page-pick-up+long-ago")), clock: stopped)
    #expect(back.snapshot().past.count == 1)
    let usual = StandInApp(try #require(Scenario("page-pick-up")), clock: stopped)
    #expect(usual.snapshot().past.isEmpty)
  }

  @Test func aNewPhoneKnowsNothing() throws {
    let app = StandInApp(try #require(Scenario("page-tonight+new")), clock: stopped)
    let snapshot = app.snapshot()
    #expect(snapshot.usual == nil && snapshot.plan == nil && snapshot.tonight == nil)
    #expect(snapshot.friends.isEmpty && snapshot.myLook == nil && snapshot.allowed.isEmpty)
  }

  @Test(arguments: Scenario.FriendsState.allCases)
  func howThingsStandWithFriendsShows(_ state: Scenario.FriendsState) throws {
    let name = "page-friends+1900"
    let usual = StandInApp(try #require(Scenario(name)), clock: stopped).snapshot()
    let app = StandInApp(try #require(Scenario("\(name)+\(state.rawValue)")), clock: stopped)
    #expect(app.snapshot().friendsNow != usual.friendsNow)
  }

  @Test func whatIsDoneStaysDone() async {
    let app = StandInApp(Scenario(page: .tonight), clock: stopped)
    #expect(!app.snapshot().lock.isLocked)
    _ = await app.carryOut(.send(.lock(.lockNow(from: .app))))
    #expect(app.snapshot().lock.isLocked)
    let task = UUID()
    _ = await app.carryOut(.send(.evening(.saveTask(id: task, text: "Post the letter"))))
    _ = await app.carryOut(.send(.evening(.tick(task, true))))
    #expect(app.snapshot().tasks.map(\.done) == [true])
  }

  @Test func fridayIsTheEveningBeforeASaturday() throws {
    let app = StandInApp(try #require(Scenario("page-ask-saturday+friday")), clock: stopped)
    let now = app.snapshot()
    #expect(now.calendar.component(.weekday, from: now.now) == 6)
  }

  @Test func anAlarmChosenIsHeldUnlessAlarmsAreOff() async throws {
    for (name, isOn) in [("page-alarm-time", true), ("page-alarm-time+no-alarms", false)] {
      let app = StandInApp(try #require(Scenario(name)), clock: stopped)
      #expect(app.snapshot().nextAlarm == .noAlarm)
      #expect(await app.carryOut(.ask(.alarms)) == .answered(.alarms, isOn))
      _ = await app.carryOut(.send(.plan(.setLine(.alarm, .init(7), ends: nil))))
      #expect(app.snapshot().alarmWeek == (isOn ? .everyDay(.init(7)) : nil))
    }
  }

  @Test func anAlarmCanBeThereFromTheStart() throws {
    for (name, isOn) in [
      ("page-ask-saturday+alarm", true), ("page-ask-saturday+alarm+no-alarms", false),
    ] {
      let app = StandInApp(try #require(Scenario(name)), clock: stopped)
      #expect(app.snapshot().alarmWeek == (isOn ? .everyDay(.init(7)) : nil))
      #expect(app.snapshot().nextAlarm != .noAlarm)
    }
  }

  @Test func iPhoneSaysYes() async {
    let app = StandInApp(Scenario(page: .tonight), clock: stopped)
    let answer = await app.carryOut(.ask(.notifications))
    #expect(answer == .answered(.notifications, true))
    #expect(app.snapshot().allowed[.notifications] == true)
  }

  @Test func askingToOpenAPageTwiceIsTwoAsks() async {
    let app = StandInApp(Scenario(page: .tonight), clock: stopped)
    _ = await app.carryOut(.send(.open(.sleep)))
    _ = await app.carryOut(.send(.open(.sleep)))
    #expect(app.toOpen?.page == .sleep && app.toOpen?.count == 2)
  }

  @Test func aStoppedClockDrawsTheSameTwice() {
    let app = StandInApp(Scenario(page: .tonight), clock: stopped)
    #expect(app.snapshot().now == app.snapshot().now)
  }
}

@MainActor @Suite struct TestAndDayScenarios {
  @Test(arguments: Scenario.TestState.allCases)
  func everyTestIsWhereItsNameSays(_ state: Scenario.TestState) throws {
    for hour in ["1000", "2100"] {
      let scenario = try #require(Scenario("page-tests+\(hour)+\(state.rawValue)"))
      let now = StandInApp(scenario, clock: stopped).snapshot()
      let trials = try #require(now.own.trials)
      let stage: Trials.Stage? =
        switch state {
        case .free, .kept, .ended: nil
        case .started: .waiting
        case .on: .running
        case .ready: .ready
        }
      #expect(trials.latest(Around(now)) == stage)
      #expect(trials.rules.map(\.habit) == (state == .kept ? [.lateCoffee] : []))
      #expect(trials.mayInvite(Around(now)) == (state == .free))
    }
  }

  @Test func theDayHasAGapAtTheHourThePictureHas() throws {
    let scenario = try #require(Scenario("page-free-gap+1440+day-busy"))
    let day = try #require(StandInApp(scenario, clock: stopped).snapshot().own.day)
    #expect(day.work?.name == "Work" && day.busy.count == 3)
    let timer = try #require(Scenario("page-gap-timer+1440+day-timer"))
    let now = StandInApp(timer, clock: stopped).snapshot()
    #expect(now.own.day?.kept.timer(at: now.now) != nil)
  }
}

@Test func aNameAsksForAnOfferOrForWhatHasHappened() {
  let scenario = Scenario("page-offer+offer-later+nights-week")
  #expect(scenario?.offer == .later)
  #expect(scenario?.past == .week)
}

/// A skipped night has a next lock, or home has no time to name and nothing to take back.
@MainActor @Test func theSkippedScenarioIsARealSkip() throws {
  let scenario = try #require(Scenario("page-tonight+skipped"))
  let stopped: @Sendable () -> Date = { Date(timeIntervalSince1970: 1_800_000_000) }
  let now = StandInApp(scenario, clock: stopped).snapshot()
  #expect(now.lock.state == .skipped)
  #expect(now.lock.next != nil)
}
