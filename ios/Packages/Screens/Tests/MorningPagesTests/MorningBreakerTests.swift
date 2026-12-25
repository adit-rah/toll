import Alarm
import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import MorningPages

/// What someone chose on one page, read on the next. Each test states a promise, and fails while it
/// doesn't hold.
struct MorningBreakerTests {
  /// The app, as far as these pages need it: their commands are kept, the plan does as it's told, and
  /// iPhone takes every alarm.
  private func after(
    _ choice: String, on page: PageID, _ now: Snapshot, planHides: LeftOut.Why? = nil
  ) -> (Snapshot, Mornings.State) {
    var now = now
    var state = Mornings.State()
    let row = page == .saturday ? "saturday" : "wake"
    for case .send(let command) in Mornings.tap(.choose(row, choice), on: page, &state, now) {
      _ = now.own.keepAlarm(command, at: now.now)
      if case .plan(let command) = command, planHides == nil { now.plan = plan(command, now.plan) }
    }
    now.now += 60
    if WakeTimes(now) != nil { now.facts[.alarmsHeld] = held(now) }
    return (now, state)
  }

  private func plan(_ command: PlanCommand, _ old: Plan?) -> Plan? {
    switch command {
    case .setLine(.alarm, let time, _):
      Plan(lines: [PlanLine(.alarm, at: time, reason: .theyChose, byHand: true)], from: .typed)
    case .remove(.alarm): Plan(lines: [], leftOut: [.init(.alarm, .theyRemovedIt)], from: .typed)
    default: old
    }
  }

  private func held(_ now: Snapshot) -> Fact<AlarmsHeld> {
    let times = WakeTimes(now)
    let rings = (-1..<8).compactMap { times?.ring(after: now.night.adding($0, in: now.calendar)) }
    return Fact(.init(rings: rings), source: .told, asOf: now.now)
  }

  private var fridayEvening: Snapshot {
    at(18, on: friday, alarm: .init(7), weekend: .init(8))
  }

  /// "Same as today" for Saturday, then "No alarm".
  @Test func noAlarmIsNoAlarmTomorrowToo() {
    let (saturday, _) = after("today", on: .saturday, fridayEvening)
    let (now, state) = after("none", on: .alarmTime, saturday)
    #expect(now.nextAlarm == .noAlarm)
    #expect(read(.alarmSet, now, state)[0] == "No alarm")
  }

  /// "No alarm" for Saturday, then a new time for every day, an hour later the same evening.
  @Test func theNewestTimeForEveryDayIsForTomorrowToo() {
    let (saturday, _) = after("none", on: .saturday, fridayEvening)
    let (now, _) = after("same", on: .alarmTime, saturday)
    let tomorrow = friday.date(at: .init(7), in: now.calendar) ?? .distantPast
    #expect(now.nextAlarm == .on(tomorrow))
  }

  /// Nothing rings on Saturday. "7:00 am every day" would say it does.
  @Test func everyDayIsNotSaidWhenTomorrowHasNoAlarm() {
    let evening = at(18, on: friday, alarm: .init(7), weekend: .init(7))
    let (now, state) = after("none", on: .saturday, evening)
    let page = read(.alarmSet, now, state)
    #expect(!page.contains("7:00 am every day"), "\(page)")
  }

  /// iPhone took tomorrow's alarm and refused the rest.
  @Test(arguments: [TimeOfDay(7), .init(8)])
  func everyDayIsNotSaidForMorningsIPhoneRefused(_ weekend: TimeOfDay) {
    var now = at(18, alarm: .init(7), weekend: weekend)
    let next = now.facts.value(.alarmsHeld, at: now.now)?.rings.first { $0 > now.now }
    now.facts[.alarmsHeld] = Fact(
      .init(rings: [next].compactMap { $0 }, trouble: .notSet), source: .told, asOf: now.now)
    let page = read(.alarmSet, now)
    #expect(!page.contains { $0.contains("every day") || $0.contains("on weekends") }, "\(page)")
  }

  /// In a hard time, on shifts or with just the lock, the plan hides its lines, and iPhone still holds
  /// the alarm from before. They ask for 5:30 am. Nothing sets it, so nothing may say it's on.
  @Test(arguments: [LeftOut.Why.situation, .justTheLock])
  func aTimeThePlanDoesNotTakeIsNeverCalledOn(_ why: LeftOut.Why) {
    var now = at(18, alarm: .init(7))
    now.plan = Plan(lines: [], leftOut: [.init(.alarm, why)], from: .typed)
    var state = Mornings.State(other: .init(5, 30))
    #expect(
      Mornings.tap(.choose("wake", "same"), on: .alarmTime, &state, now).last == .go(.alarmSet))
    let page = read(.alarmSet, now, state)
    #expect(page.first == "Set your own alarm for 5:30 am.", "\(page)")
  }
}
