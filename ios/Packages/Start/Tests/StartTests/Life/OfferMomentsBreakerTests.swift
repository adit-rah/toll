import Alarm
import Foundation
import Promises
import Testing

@testable import Start

// Timed: it waits in real seconds for work that ends by itself.

/// Changes for one night, answered at a bad moment, and by someone careful.
@MainActor @Suite(.serialized) struct OfferMomentsBreakerTests {
  /// 7:30 the next morning, and a late one until 11:30 pm.
  nonisolated static let early = 31.5
  nonisolated static let late = 22.5

  @Test(arguments: [early, late]) func aYesLastsOneNight(_ event: Double) async {
    let life = await OfferLife.evening([event])
    let someone = life.someone
    let usual = life.times(someone.status.span)
    let words = life.words
    await life.answer(true)
    await someone.launch()
    let agreed = life.times(someone.status.span)
    #expect(agreed != usual)
    #expect(words.contains(OfferLife.written(agreed[0])), "\(words)")
    if event == Self.early {
      #expect(words.contains(OfferLife.written(agreed[1])), "\(words)")
      #expect(words.contains("7:30 am"), "\(words)")
    }
    life.night("agreed")
    for _ in 0..<3 {
      await life.nextDay()
      #expect(life.times(someone.status.span) == usual)
      life.night("after")
    }
  }

  @Test(arguments: [false, true]) func theStepsBeforeTheClocksChangeEndOnSunday(_ both: Bool) async
  {
    let life = await OfferLife.evening(both ? [Self.early] : [], month: 3, day: 3)
    let someone = life.someone
    if both { await life.answer(true) }
    #expect(life.offer.map { OfferLife.name($0.change) } == "clocksChange")
    await life.answer(true)
    let first = both ? TimeOfDay(22, 0) : TimeOfDay(22, 45)
    let locks = [
      first, TimeOfDay(22, 30), TimeOfDay(22, 15), TimeOfDay(22, 0), TimeOfDay(23, 0),
      TimeOfDay(23, 0),
    ]
    for (index, lock) in locks.enumerated() {
      let unlock = both && index == 0 ? TimeOfDay(6, 30) : TimeOfDay(7, 30)
      #expect(life.times(someone.status.span) == [lock, unlock], "night \(index)")
      life.night("night \(index)")
      await life.nextDay()
    }
  }

  @Test(arguments: [[3, 6], [10, 30]]) func aYesOnTheNightTheClocksChange(_ on: [Int]) async {
    let life = await OfferLife.evening([Self.early], month: on[0], day: on[1])
    await life.answer(true)
    #expect(life.times(life.someone.status.span) == [TimeOfDay(22, 0), TimeOfDay(6, 30)])
    life.night("the clocks change")
    await life.nextDay()
    #expect(life.times(life.someone.status.span) == [TimeOfDay(23, 0), TimeOfDay(7, 30)])
  }

  @Test(arguments: ["twice", "full", "stuck", "closed", "zone"])
  func thePlanAndTheLockAgreeAfterABadMoment(_ moment: String) async {
    let life = await OfferLife.evening([Self.early])
    let someone = life.someone
    guard let id = life.offer?.id else {
      Issue.record("no offer")
      return
    }
    if moment == "full" { someone.iPhone.set { $0.isFull = true } }
    if moment == "stuck" { someone.iPhone.stick(.lockWait) }
    if moment == "twice" {
      let host: AppHost = someone.host
      async let one = host.carryOut(.send(.plan(.answer(id, yes: true))))
      async let two = host.carryOut(.send(.plan(.answer(id, yes: true))))
      _ = await (one, two)
    } else {
      await someone.tap("accept")
    }
    someone.iPhone.set { $0.isFull = false }
    if moment == "stuck" { someone.iPhone.stick() }
    if moment == "zone" { someone.iPhone.set { $0.zone = "America/Vancouver" } }
    if moment == "closed" { await someone.launch() } else { await someone.front() }
    await someone.host.settled()
    let changed = moment != "full"
    #expect(
      life.times(someone.status.span)
        == (changed
          ? [TimeOfDay(22, 0), TimeOfDay(6, 30)] : [TimeOfDay(23, 0), TimeOfDay(7, 30)]),
      "\(moment)")
    let planned = someone.host.snapshot().tonight?.lines.first { $0.line.kind == .lock }?.at
    #expect(planned == someone.status.span?.lock, "\(moment)")
    // What didn't happen can still be asked.
    #expect((life.offer != nil) == !changed, "\(moment)")
    life.night(moment)
    await life.nextDay()
    #expect(life.times(someone.status.span) == [TimeOfDay(23, 0), TimeOfDay(7, 30)], "\(moment)")
  }

  @Test func theEventMovesOrGoes() async {
    let life = await OfferLife.evening([Self.early])
    let someone = life.someone
    await life.calendarChanges(to: [32])
    #expect(life.words.contains("8:00 am"), "\(life.words)")
    #expect(life.words.contains("wake at 7:00 am"), "\(life.words)")
    life.phoneDay.allowed = false
    await life.calendarChanges(to: [32])
    #expect(life.offer == nil)
    #expect(!life.home.joined().contains("wake at"), "\(life.home)")
    #expect(life.times(someone.status.span) == [TimeOfDay(23, 0), TimeOfDay(7, 30)])
  }

  @Test(arguments: [early, late]) func aNoIsHeardAllEvening(_ event: Double) async {
    let life = await OfferLife.evening([event])
    let someone = life.someone
    let was = someone.status.span
    await life.answer(false)
    for minutes in [1, 30, 60] {
      #expect(someone.status.span == was)
      #expect(life.offer == nil, "asked again")
      someone.wait(minutes: minutes)
      await someone.launch()
    }
  }

  nonisolated static let careful: [Situation] = [
    .healthCaution, .troubleSleeping, .justTheLock, .shifts, .newBaby, .ill, .hardTime,
  ]

  /// They say so while the question is open.
  @Test(arguments: careful) func nobodyCarefulIsAskedToLockEarlier(_ why: Situation) async {
    let life = await OfferLife.evening([Self.early])
    let someone = life.someone
    #expect(life.offer != nil)
    let was = someone.status.span
    _ = await someone.host.carryOut(.send(.plan(.set(why, true))))
    await someone.host.settled()
    await someone.tap("accept")
    await someone.host.settled()
    #expect(someone.status.span == was)
    await someone.launch()
    #expect(life.offer == nil)
    #expect(!life.home.joined().contains("arlier tomorrow"), "\(life.home)")
    someone.open(PageID("offer"))
    #expect(someone.page?.main?.id != "accept")
  }

  @Test func theSecondAlarmIsForThatMorningAlone() async {
    let life = await OfferLife.evening([])
    let someone = life.someone
    let big = someone.host.snapshot().night.adding(3, in: life.calendar)
    _ = await someone.host.carryOut(.send(.plan(.comingUp(first: big, last: big))))
    await someone.host.settled()
    for day in 0..<5 {
      // Within a day of it, it's held by its time alone.
      let second = someone.iPhone.state.withLock { $0.alarms.values.compactMap(\.rings) }.filter {
        switch $0 {
        case .once(let at): life.times(Span(lock: at, unlock: at)).first == TimeOfDay(7, 35)
        case .next(let time): time == TimeOfDay(7, 35)
        case .weekly: false
        }
      }
      #expect(second.count == (day < 3 ? 1 : 0), "day \(day): \(second)")
      await life.nextDay()
    }
  }

  @Test func theCurtainsAreForSomeoneWhoCantGetOutside() async {
    let life = await OfferLife.evening([])
    let someone = life.someone
    _ = await someone.host.carryOut(
      .send(.plan(.told(question: PlanQuestion.outside.rawValue, answers: ["no"]))))
    someone.wait(till: 7, 40)
    await someone.front()
    var said = life.home
    someone.open(PageID("why-goOutside"))
    if someone.pageID == PageID("why-goOutside") { said += someone.page?.shown ?? [] }
    #expect(said.contains { $0.contains("urtains") }, "\(said)")
    #expect(!said.contains { $0.hasPrefix("Go outside") }, "\(said)")
  }
}
