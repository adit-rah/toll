import BadNightPages
import Foundation
import Messages
import PlanEngine
import Promises
import SavedFiles
import StandIns
import StartKeepers
import Testing
import TheDay
import Trials

@testable import Start

@MainActor final class Folder {
  let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  deinit { try? FileManager.default.removeItem(at: url) }
  var context: PartContext { PartContext(kept: url) }
}

private func evening(_ day: Int = 0) -> Snapshot {
  var now = Snapshot.standIn(
    People.losesTrack, at: TimeOfDay(18, 0), night: Night(year: 2026, month: 12, day: 28))
  now.now = now.now.addingTimeInterval(Double(day) * 86_400)
  now.situation = []
  now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
  now.facts[.recentSleepStarts] = Fact(
    (1...14).reversed().map {
      SleepStart(
        Night(containing: now.now, in: now.calendar).adding(-$0, in: now.calendar),
        TimeOfDay(23, 40))
    }, source: .measured(nights: 14), asOf: now.now)
  return now
}

@MainActor private final class AlwaysTells: HostedPart {
  func fill(_ now: inout Snapshot) {}
  func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? { nil }
  func forget() {}
  var changed: () -> Void = {}
  func tellsPlan(_ now: Snapshot) -> [PlanCommand] { [.told(question: "test", answers: ["off"])] }
}

private let pair = Pair(
  Change(.lateCoffee, at: .init(14, 50)), Change(.brightLights, at: .init(22, 0)))
private let running = FactKey<Bool>("test.running")

@MainActor struct TrialsKeeperTests {
  private let folder = Folder()

  private func send(_ command: TrialCommand, _ keeper: TrialsKeeper, _ now: Snapshot) async throws {
    let own = try OwnCommand(TrialCommand.part, command)
    #expect(await keeper.carryOut(.own(own), at: now.now) == .done)
  }

  private func shown(_ keeper: TrialsKeeper, _ now: Snapshot) -> Snapshot {
    var now = now
    keeper.fill(&now)
    return now
  }

  @Test func aTestIsThereTheNextTimeTheAppOpens() async throws {
    let keeper = TrialsKeeper(folder.context)
    #expect(shown(keeper, evening()).own.trials == Trials())
    try await send(.start(pair), keeper, evening())
    let now = shown(keeper, evening())
    #expect(now.own.trials?.all.count == 1)
    #expect(now.facts.value(running, at: now.now) == true)
    #expect(shown(TrialsKeeper(folder.context), evening()).own.trials == now.own.trials)
  }

  @Test func thePlanIsToldOnceAndAgainWhenItEndsByItself() async throws {
    let keeper = TrialsKeeper(folder.context)
    _ = shown(keeper, evening())
    #expect(keeper.tellsPlan(evening()).isEmpty)
    try await send(.start(pair), keeper, evening())
    guard case .told("test", let said)? = keeper.tellsPlan(evening()).first else {
      Issue.record("The plan wasn't told")
      return
    }
    #expect(said.count == 21 && said.first == "on")
    for day in 1...3 {
      _ = shown(keeper, evening(day))
      #expect(keeper.tellsPlan(evening(day)).isEmpty)
    }
    var ill = evening(4)
    ill.situation = .ill
    #expect(shown(keeper, ill).own.trials?.all.last?.ended == .somethingChanged)
    #expect(keeper.tellsPlan(ill) == [.told(question: "test", answers: ["off"])])
    #expect(keeper.tellsPlan(ill).isEmpty)
    // The next time the app opens it's said again, in case the plan missed it.
    let next = TrialsKeeper(folder.context)
    _ = shown(next, evening(5))
    #expect(next.tellsPlan(evening(5)) == [.told(question: "test", answers: ["off"])])
  }

  @Test func withNoHealthAnswerItNeverStartsOne() async throws {
    let keeper = TrialsKeeper(folder.context)
    var now = evening()
    now.facts[.healthAnswer] = nil
    _ = shown(keeper, now)
    try await send(.start(pair), keeper, now)
    #expect(shown(keeper, now).own.trials?.all.isEmpty == true)
  }

  private func says(_ now: Snapshot) -> Message? {
    let calendar = now.calendar
    let messenger = Messenger(
      appName: "Appname", plan: StandInPlan(People.losesTrack), calendar: { calendar })
    return messenger.message(for: now)?.message
  }

  @Test func theHomeScreenSaysWhatTodayAsksFor() async throws {
    let keeper = TrialsKeeper(folder.context)
    _ = shown(keeper, evening())
    try await send(.start(pair), keeper, evening())
    #expect(shown(keeper, evening()).facts.value(.testHabit, at: evening().now) == nil)
    var habits: Set<String> = []
    for day in 1...10 {
      let now = shown(keeper, evening(day))
      let habit = try #require(now.facts.value(.testHabit, at: now.now))
      habits.insert(habit)
      #expect(now.facts.value(.testDay, at: now.now) == day)
      #expect(now.facts.value(.testDays, at: now.now) == 10)
      if habit == "brightLights" {
        #expect(says(now)?.title.text == "Dim your lights at 10:00 pm")
      }
      // Nobody is told yesterday's in the morning.
      #expect(now.facts.value(.testHabit, at: now.now.addingTimeInterval(13 * 3600)) == nil)
    }
    #expect(habits == ["lateCoffee", "brightLights"])
  }

  @Test func resultsWaitForTheDayAfterABadNight() async throws {
    let keeper = TrialsKeeper(folder.context)
    _ = shown(keeper, evening())
    try await send(.start(pair), keeper, evening())
    for day in 1...11 { _ = shown(keeper, evening(day)) }
    let now = evening(11)
    #expect(shown(keeper, now).facts.value(.testReady, at: now.now) == 10)
    var short = now
    short.facts[.lastNightMinutes] = Fact(250, source: .measured(nights: 1), asOf: now.now)
    #expect(shown(keeper, short).facts.value(.testReady, at: now.now) == nil)
    var rough = now
    rough.situation = [.veryShortNight]
    #expect(shown(keeper, rough).facts.value(.testReady, at: now.now) == nil)
    // Said for a week, and then only where the tests are.
    let later = evening(18)
    #expect(shown(keeper, later).facts.value(.testReady, at: later.now) == nil)
  }

  /// Whether they said "Badly" has to be known before the results are spoken of.
  @Test func theBadNightIsFilledInFirst() throws {
    let parts = folder.context.found
    let rough = try #require(parts.firstIndex { $0 is RoughDayKeeper })
    let trials = try #require(parts.firstIndex { $0 is TrialsKeeper })
    #expect(rough < trials)
  }

  @Test func deletingEverythingForgetsIt() async throws {
    let keeper = TrialsKeeper(PartContext(kept: nil))
    _ = shown(keeper, evening())
    try await send(.start(pair), keeper, evening())
    keeper.forget()
    #expect(shown(keeper, evening()).own.trials == Trials())
  }
}

final class PretendDay: DayPhone {
  var allowed: Bool?
  var rings: [Date?] = []
  var reads = 0
  /// The hours its events start at.
  var events = [10.0]
  func ask() async -> Bool {
    allowed = true
    return true
  }
  func calendars() -> [NamedCalendar] { [NamedCalendar(id: "w", name: "Work")] }
  func busy(in id: String, _ day: DateInterval) -> [DateInterval] {
    reads += 1
    guard id == "w" else { return [] }
    return events.map {
      DateInterval(start: day.start.addingTimeInterval($0 * 3600), duration: 3600)
    }
  }
  func ring(at time: Date?) async { rings.append(time) }
  var changed: () -> Void = {}
  /// Every timed event of every calendar.
  var all: [DateInterval] = []
  /// The read away from the drawing thread doesn't come back while this is on.
  var holdsAhead = false
  func busyAhead(_ span: DateInterval) async -> [DateInterval] {
    while holdsAhead { try? await Task.sleep(for: .milliseconds(5)) }
    return busy(span)
  }
  func busy(_ span: DateInterval) -> [DateInterval] {
    all.filter { $0.end > span.start && $0.start < span.end }
  }
}

@MainActor struct DayKeeperTests {
  private let folder = Folder()
  private let phone = PretendDay()

  private func send(_ command: DayCommand, _ keeper: DayKeeper, _ now: Snapshot) async throws {
    let own = try OwnCommand(DayCommand.part, command)
    #expect(await keeper.carryOut(.own(own), at: now.now) == .done)
  }

  private func shown(_ keeper: DayKeeper, _ now: Snapshot) -> Snapshot {
    var now = now
    keeper.fill(&now)
    return now
  }

  @Test func onlyTheCalendarTheyPickIsRead() async throws {
    let keeper = DayKeeper(folder.context, phone: phone)
    var now = shown(keeper, evening())
    #expect(now.allowed[.calendar] == nil && now.own.day?.calendars == [])
    #expect(await keeper.ask(.calendar) == true)
    #expect(await keeper.ask(.alarms) == nil)
    now = shown(keeper, evening())
    #expect(now.allowed[.calendar] == true && now.own.day?.calendars.count == 1)
    #expect(now.own.day?.busy == [] && phone.reads == 0)
    try await send(.pick(.calendar("w")), keeper, evening())
    #expect(shown(keeper, evening()).own.day?.busy.count == 1)
    _ = shown(keeper, evening())
    #expect(phone.reads == 1)
    #expect(shown(DayKeeper(folder.context, phone: phone), evening()).own.day?.work?.name == "Work")
  }

  @Test func aCalendarTakenAwayIsForgottenByThePlan() {
    let phone = PretendDay()
    let keeper = DayKeeper(folder.context, phone: phone)
    #expect(keeper.calendarTimes(evening()) == nil && keeper.tellsPlan(evening()).isEmpty)
    phone.allowed = false
    let times = keeper.calendarTimes(evening())
    #expect(times != nil && times?.lastEnd == nil && times?.firstStart == nil)
    #expect(keeper.tellsPlan(evening()) == [.calendarWeek([])])
  }

  @Test func aGapIsOfferedWithButtonsTheDayTakes() async throws {
    let phone = PretendDay()
    phone.allowed = true
    phone.events = [10, 14]
    let keeper = DayKeeper(folder.context, phone: phone)
    var now = evening()
    now.now = now.now.addingTimeInterval(-6 * 3600)
    _ = shown(keeper, now)
    try await send(.pick(.calendar("w")), keeper, now)
    now = shown(keeper, now)
    let offered = try #require(now.facts.value(.gapsOffered, at: now.now)?.first)
    #expect(offered.contains(now.now))
    let notNow = try #require(now.facts.value(.gapNotNow, at: now.now))
    #expect(await keeper.carryOut(notNow, at: now.now) == .done)
    now.facts = evening().facts
    #expect(shown(keeper, now).facts.value(.gapsOffered, at: now.now) == nil)
  }

  @Test func theTimerRingsWhenThePageSaysAndEndingItTakesTheRingAway() async throws {
    let keeper = DayKeeper(folder.context, phone: phone)
    _ = shown(keeper, evening())
    try await send(.startTimer, keeper, evening())
    let until = shown(keeper, evening()).own.day?.kept.timer(at: evening().now)
    #expect(until == evening().now.addingTimeInterval(600))
    #expect(phone.rings == [until])
    try await send(.endTimer, keeper, evening())
    #expect(phone.rings == [until, nil])
    try await send(.looked, keeper, evening())
    #expect(phone.rings.count == 2)
  }

  @Test func aPhoneWithNoCalendarStillKeepsTheAnswer() async throws {
    let keeper = DayKeeper(folder.context, phone: nil)
    _ = shown(keeper, evening())
    #expect(await keeper.ask(.calendar) == nil)
    try await send(.pick(.none), keeper, evening())
    #expect(shown(keeper, evening()).own.day?.kept.picked == Picked.none)
  }
}

/// Has one thing to say to the plan, once.
private final class Says: HostedPart {
  var changed: () -> Void = {}
  private var isSaid = false
  func fill(_ snapshot: inout Snapshot) {}
  func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? { nil }
  func forget() {}
  func tellsPlan(_ now: Snapshot) -> [PlanCommand] {
    defer { isSaid = true }
    return isSaid ? [] : [.told(question: "test", answers: ["off"])]
  }
}

@MainActor struct TellingThePlanTests {
  private func host(_ start: PretendStart) -> AppHost {
    AppHost(
      Starter(start), phone: AsksNothing(), keepers: [Says()], sky: .toronto,
      clock: { evening().now }, calendar: { evening().calendar })
  }

  @Test func itHearsWithoutATap() async {
    var phone = Phone()
    phone.planFile = .aPlan
    let start = PretendStart(phone)
    let host = host(start)
    await host.refresh()
    await host.refresh()
    #expect(start.planHeard == [.told(question: "test", answers: ["off"])])
  }

  /// Whoever wants out never waits for the plan.
  @Test func aTapOnTheLockTellsThePlanNothing() async {
    var phone = Phone()
    phone.planFile = .aPlan
    let start = PretendStart(phone)
    let host = AppHost(
      Starter(start), phone: AsksNothing(), keepers: [AlwaysTells()], sky: .toronto,
      clock: { evening().now }, calendar: { evening().calendar })
    await host.refresh()
    let before = start.planHeard.count
    #expect(before > 0)
    _ = await host.carryOut(.send(.lock(.unlock(.urgent))))
    #expect(start.planHeard.count == before)
  }

  /// "Leave today out" on a widget, with the app closed.
  @Test func aTapOnTheHomeScreenReachesTheTest() async throws {
    let folder = Folder()
    var phone = Phone()
    phone.planFile = .aPlan
    let start = PretendStart(phone)
    let host = AppHost(
      Starter(start), phone: AsksNothing(), keepers: [TrialsKeeper(folder.context)],
      sky: .toronto, clock: { evening().now }, calendar: { evening().calendar })
    let own = try OwnCommand(TrialCommand.part, TrialCommand.notNow)
    await host.carryOut(fromOutside: .own(own))
    let kept = TrialsKeeper(folder.context)
    var now = evening()
    kept.fill(&now)
    #expect(now.own.trials?.refused != nil)
  }

  @Test func aPlanThatCantBeReadIsToldLater() async {
    var phone = Phone()
    phone.planFile = .unreadable
    let start = PretendStart(phone)
    let part = Says()
    let host = AppHost(
      Starter(start), phone: AsksNothing(), keepers: [part], sky: .toronto,
      clock: { evening().now }, calendar: { evening().calendar })
    await host.refresh()
    #expect(start.planHeard.isEmpty)
    // It wasn't asked either, so it still has it to say.
    #expect(!part.tellsPlan(evening()).isEmpty)
  }
}

private struct AsksNothing: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}
