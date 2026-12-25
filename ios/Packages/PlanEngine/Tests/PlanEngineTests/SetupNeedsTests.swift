import Foundation
import Promises
import Testing

@testable import PlanEngine

private func hours(_ lock: (Int, Int), _ unlock: (Int, Int)) -> UsualHours.Hours {
  .init(lock: .init(lock.0, lock.1), unlock: .init(unlock.0, unlock.1))
}

extension World {
  fileprivate func signs(_ ticked: [HealthSign]) async {
    let values = ticked.map(\.rawValue)
    _ = await planner.send(.told(question: "healthSigns", answers: values), at: at(0, 12))
  }
  fileprivate func check(_ answer: String) async {
    _ = await planner.send(.told(question: "health", answers: [answer]), at: at(0, 12))
  }
  fileprivate var answer: HealthAnswer { planner.healthAnswer() }
  fileprivate var sleepy: Bool? {
    planner.facts(at: at(0, 13)).value(.fallsAsleepInDay, at: at(0, 13))
  }
}

@Suite struct TwoHealthQuestionsTests {
  @Test(arguments: [[], [HealthSign.snores], HealthSign.allCases])
  func signsNeverAnswerTheHealthCheck(_ ticked: [HealthSign]) async {
    let world = World(store: FakeStore())
    await world.signs(ticked)
    #expect(world.answer == .notAsked)
  }

  @Test(arguments: [("no", HealthAnswer.clear), ("yes", .careful), ("skip", .careful)])
  func tickingAndUntickingLeaveTheCheckAsAnswered(_ told: String, _ answer: HealthAnswer) async {
    let world = World(store: FakeStore())
    await world.check(told)
    await world.signs(HealthSign.allCases)
    #expect(world.answer == answer)
    await world.signs([])
    #expect(world.answer == answer)
  }

  @Test func anAnswerSavedBeforeCountsAsTheCheck() {
    let yes = FakeStore(.data(Data(#"{"answers":{"health":true}}"#.utf8)))
    #expect(World(store: yes).answer == .careful)
    #expect(World().answer == .clear)
  }

  @Test func takingCautionOffNeverAnswersTheCheck() async {
    let world = World(store: FakeStore())
    _ = await world.planner.send(.set(.healthCaution, false), at: world.at(0, 12))
    #expect(world.answer == .notAsked)
  }
}

@Suite struct FallsAsleepInDayTests {
  @Test func trueWhileTickedAndFalseOnceUnticked() async {
    let world = World()
    await world.signs([.snores])
    #expect(world.sleepy == nil)
    await world.signs([.sleepyByDay])
    #expect(world.sleepy == true)
    await world.signs([])
    #expect(world.sleepy == false)
  }

  @Test func keptForSomeoneWhoseSleepTimesAreHiddenAndCanBeForgotten() async {
    let world = World()
    _ = await world.planner.send(
      .told(question: "keepsUp", answers: ["troubleSleeping"]), at: world.at(0, 12))
    await world.signs([.sleepyByDay])
    #expect(world.sleepy == true)
    let fact = FactKey<Bool>.fallsAsleepInDay.id
    _ = await world.planner.send(.forget(fact: fact), at: world.at(0, 12))
    #expect(world.sleepy == nil)
  }
}

@Suite struct ChosenLockTimesTests {
  let typed = UsualHours(
    weeknights: hours((22, 30), (6, 30)), weekend: hours((1, 0), (10, 0)))

  private func send(_ command: PlanCommand, _ world: World) async -> PlanAnswer {
    await world.planner.send(command, at: world.at(0, 12))
  }

  @Test func keptExactlyAsChosenAndSayNothingAboutSleep() async {
    let world = World()
    #expect(await send(.lockTimes(typed), world) == .done)
    #expect(world.lock.usual() == typed)
    let now = world.at(0, 12)
    let facts = world.planner.facts(at: now)
    #expect(facts.value(.asleep, at: now) == nil)
    #expect(facts.value(.asleepWeekend, at: now) == nil)
    let plan = world.planner.plan(at: now)
    #expect(plan?.from == .typed)
    #expect(plan?.weekend?.first { $0.kind == .lock }?.time == TimeOfDay(1, 0))
    #expect(plan?.line(.lock)?.reason == .theyChose)
    #expect(plan?.line(.unlock)?.reason == .theyChose)
    #expect(plan?.heldWeekend != true)
  }

  @Test func eachWeekdayKeepsItsOwn() async {
    var own = typed
    own.byWeekday[6] = hours((23, 30), (8, 0))
    let world = World()
    #expect(await send(.lockTimes(own), world) == .done)
    #expect(world.lock.usual() == own)
  }

  private func time(_ kind: PlanLineKind, _ lines: [PlanLine]?) -> TimeOfDay? {
    lines?.first { $0.kind == kind }?.time
  }

  @Test func sleepTimesTypedBeforeStayAndSayWhenTheyWake() async {
    let world = World()
    _ = await send(.told(question: "wakes", answers: ["alarm"]), world)
    _ = await send(.told(question: "coffee", answers: ["moreAfterLunch"]), world)
    _ = await send(.usualTimes(asleep: .init(23, 0), awake: .init(7, 30), weekend: false), world)
    _ = await send(.usualTimes(asleep: .init(0, 0), awake: .init(10, 0), weekend: true), world)
    let same = UsualHours(every: hours((21, 0), (9, 0)))
    #expect(await send(.lockTimes(same), world) == .done)
    let now = world.at(0, 12)
    #expect(world.planner.facts(at: now).value(.asleep, at: now) == TimeOfDay(23, 0))
    let plan = world.planner.plan(at: now)
    #expect(time(.lock, plan?.lines) == TimeOfDay(21, 0))
    #expect(time(.unlock, plan?.lines) == TimeOfDay(9, 0))
    #expect(time(.alarm, plan?.lines) == TimeOfDay(7, 30))
    #expect(time(.lastCoffee, plan?.lines) == TimeOfDay(21, 0).adding(-Numbers.coffee))
    #expect(time(.alarm, plan?.weekend) == TimeOfDay(8, 30))
    #expect(plan?.heldWeekend == true)
    // The first night is a Sunday, so day 5 is a Friday.
    let friday = world.planner.tonight(world.night(5))?.lines.first { $0.line.kind == .alarm }
    #expect(friday?.line.time == TimeOfDay(8, 30))
  }

  @Test func takenBackByAnEmptySetTheLockFollowsSleepAgain() async {
    let world = World()
    _ = await send(.usualTimes(asleep: .init(23, 30), awake: .init(7, 0), weekend: false), world)
    _ = await send(.lockTimes(typed), world)
    #expect(await send(.lockTimes(UsualHours(byWeekday: [:])), world) == .done)
    #expect(world.lock.usual() == UsualHours(every: hours((23, 0), (7, 0))))
  }

  @Test func takenBackWithNoSleepTimesTheLockKeepsItsHours() async {
    let world = World()
    _ = await send(.lockTimes(typed), world)
    let answer = await send(.lockTimes(UsualHours(byWeekday: [:])), world)
    #expect(answer == .notApplied(.notSetUp))
    #expect(world.lock.usual() == typed)
    #expect(world.planner.plan(at: world.at(0, 12))?.line(.lock)?.time == TimeOfDay(22, 30))
    _ = await send(.usualTimes(asleep: .init(23, 30), awake: .init(7, 0), weekend: false), world)
    #expect(world.lock.usual() == UsualHours(every: hours((23, 0), (7, 0))))
  }

  @Test func typedSleepTimesReplaceThem() async {
    let world = World()
    _ = await send(.lockTimes(typed), world)
    _ = await send(
      .usualTimes(asleep: .init(23, 30), awake: .init(7, 0), weekend: false), world)
    #expect(world.lock.usual() == UsualHours(every: hours((23, 0), (7, 0))))
  }

  @Test func aLockInTheDayWaitsForTheDayQuestion() async {
    let world = World()
    let day = UsualHours(every: hours((9, 0), (16, 0)))
    #expect(await send(.lockTimes(day), world) == .needsANewTime(.lock))
    #expect(world.lock.usual() == nil)
    _ = await send(.told(question: "sleepsInDay", answers: ["yes"]), world)
    #expect(world.lock.usual() == day)
  }

  @Test func timesTheLockRefusesAreNotKept() async {
    let world = World()
    world.lock.refuse(true)
    #expect(await send(.lockTimes(typed), world) == .notApplied(.tooManyLockTimes))
    #expect(world.planner.plan(at: world.at(0, 12)) == nil)
  }

  @Test func aTypedWeekendHeldToAnHourSaysSo() async {
    let world = World()
    _ = await send(.usualTimes(asleep: .init(23, 0), awake: .init(7, 0), weekend: false), world)
    _ = await send(.usualTimes(asleep: .init(23, 30), awake: .init(8, 0), weekend: true), world)
    #expect(world.planner.plan(at: world.at(0, 12))?.heldWeekend != true)
    _ = await send(.usualTimes(asleep: .init(1, 0), awake: .init(10, 0), weekend: true), world)
    #expect(world.planner.plan(at: world.at(0, 12))?.heldWeekend == true)
  }
}
