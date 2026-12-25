import Foundation
import Promises
import Testing

@testable import PlanEngine

extension World {
  fileprivate func send(_ command: PlanCommand, day: Int) async {
    _ = await planner.send(command, at: at(day, 12))
  }
  /// A plan already under way, from times they typed.
  fileprivate func running() async {
    await send(.usualTimes(asleep: .init(23, 30), awake: .init(7, 0), weekend: false), day: 0)
    _ = planner.plan(at: at(1, 12))
  }
}

@Suite struct ListOfChangesTests {
  @Test func theFirstNightHasItsLock() async {
    let world = World()
    await world.running()
    let first = world.planner.history().last
    #expect(first?.after == TimeOfDay(23, 0))
  }

  @Test func coffeeFromTheirAnswerIsListedWithItsTimeAndSaysTheyAddedNothing() async {
    let world = World()
    await world.running()
    await world.send(.told(question: "coffee", answers: ["moreAfterLunch"]), day: 2)
    let event = world.planner.history().first
    #expect(event?.what == .added(.lastCoffee))
    #expect(event?.after == TimeOfDay(23, 0).adding(-Numbers.coffee))
    #expect(event?.why == .answered(.coffee))
  }

  @Test func aCoffeeLineTheyAddedIsSaidToBeAddedByThem() async {
    let world = World()
    await world.running()
    await world.send(.add(.lastCoffee), day: 2)
    let line = world.planner.plan(at: world.at(2, 12))?.line(.lastCoffee)
    #expect(line?.reason == .theyAddedIt)
    #expect(line?.time == TimeOfDay(23, 0).adding(-Numbers.coffee))
    #expect(line.map { PlanWords.reason($0).text } == "You added it")
  }

  @Test func timesTheyChangeKeepWhatTheyWere() async {
    let world = World()
    await world.running()
    await world.send(.setLine(.lock, .init(22, 45), ends: nil), day: 3)
    let event = world.planner.history().first
    #expect(event?.before == TimeOfDay(23, 0))
    #expect(event?.after == TimeOfDay(22, 45))
    #expect(event?.why == .theyChose)
  }

  @Test func newLockTimesAreListedForWeeknightsAndTheWeekend() async {
    let world = World()
    await world.running()
    let times = UsualHours(
      weeknights: .init(lock: .init(22, 0), unlock: .init(7, 0)),
      weekend: .init(lock: .init(0, 30), unlock: .init(7, 0)))
    await world.send(.lockTimes(times), day: 3)
    let history = world.planner.history()
    let week = history.first { $0.what == .byHand(.lock, .init(22, 0)) }
    #expect(week?.before == TimeOfDay(23, 0))
    #expect(history.first?.after == TimeOfDay(0, 30))
  }

  @Test func anOldListReadsAsBefore() {
    let old = #"{"answers":{"health":false},"history":[{"at":0,"what":{"added":{"_0":"lock"}}}]}"#
    let world = World(store: FakeStore(.data(Data(old.utf8))))
    let event = world.planner.history().last
    #expect(event?.what == .added(.lock))
    #expect(event?.why == nil)
  }
}

@Suite struct AnsweredIsAnsweredTests {
  private func night(_ asFar: Bool) -> State {
    var state = State()
    state.moves.earlier = Numbers.mostEarlier
    state.moves.saidAsFar = asFar
    return state
  }

  @Test func theAnswersAreKeptAcrossAReopen() throws {
    var state = night(true)
    state.waits.unlockedAsked = Night(year: 2027, month: 1, day: 10)
    let again = try JSONDecoder().decode(State.self, from: JSONEncoder().encode(state))
    #expect(again.moves.saidAsFar)
    #expect(again.waits.unlockedAsked == state.waits.unlockedAsked)
  }

  @Test func aNewBaselineAsksAsFarAgain() {
    var moves = night(true).moves
    moves.forgetBaseline()
    #expect(!moves.saidAsFar)
  }
}
