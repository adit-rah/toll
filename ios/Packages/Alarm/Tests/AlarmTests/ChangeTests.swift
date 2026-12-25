import Foundation
import Promises
import StandIns
import Testing

@testable import Alarm

/// One morning that's different from the rest. December 25 is a Friday.
struct ChangeTests {
  let phone = FakePhone()
  let calendar = People.losesTrack.calendar
  let friday = Night(year: 2026, month: 12, day: 25)

  private func update(_ now: Snapshot) async -> Snapshot {
    now.knowing(await Alarms(phone).update(for: now))
  }

  private func evening(_ choices: AlarmChoices = .init()) -> Snapshot {
    someone(20, on: friday, weekend: .init(8), choices: choices)
  }

  @Test func aSaturdayAtAnotherTimeIsThatSaturdayOnly() async {
    _ = await update(evening())
    let now = await update(evening(.init(once: .init(friday, .init(7)))))
    #expect(now.nextAlarm == .on(moment(26, 7)))
    // Weeks later, without the app.
    let rang = await phone.pass(now.now, to: moment(24, 12, month: 1, year: 2027), in: calendar)
    let saturdays = rang.filter { calendar.component(.weekday, from: $0) == 7 }
    #expect(saturdays.map(now.clock) == [7, 8, 8, 8, 8].map { TimeOfDay($0) })
    #expect(rang.count == 30)
  }

  @Test func theRepeatingAlarmComesBackWhenThatMorningIsOver() async {
    let choices = AlarmChoices(once: .init(friday, .init(7)))
    _ = await update(evening(choices))
    // Rung at 7:00 am. The usual 8:00 am doesn't ring as well.
    let early = await update(
      snapshot(moment(26, 7, 1), weekend: .init(8), choices: choices))
    #expect(early.nextAlarm == .on(moment(27, 8)))
    let rang = await phone.pass(moment(26, 7, 1), to: moment(26, 12), in: calendar)
    #expect(rang == [])
    _ = await update(snapshot(moment(26, 12), weekend: .init(8), choices: choices))
    #expect(await phone.ours == 7)
  }

  @Test func noAlarmTomorrowIsNoAlarmTomorrowAndThenTheUsual() async {
    let now = await update(evening(.init(once: .init(friday, nil))))
    #expect(now.nextAlarm == .on(moment(27, 8)))
    let rang = await phone.pass(now.now, to: moment(2, 12, month: 1, year: 2027), in: calendar)
    #expect(rang.first == moment(27, 8))
    #expect(rang.last == moment(2, 8, month: 1, year: 2027))
  }

  @Test func aChangeAWeekAheadLeavesThisWeekAlone() async {
    let next = friday.adding(7, in: calendar)
    // Morning, so that Friday week is in sight.
    let now = await update(
      snapshot(moment(26, 6), weekend: .init(8), choices: .init(once: .init(next, .init(6)))))
    let rang = await phone.pass(now.now, to: moment(2, 12, month: 1, year: 2027), in: calendar)
    #expect(rang.first == moment(26, 8))
    #expect(rang.last == moment(2, 6, month: 1, year: 2027))
    #expect(rang.count == 8)
  }

  private func early(_ now: Snapshot, _ night: Night, _ time: TimeOfDay) -> Snapshot {
    var now = now
    let line = PlanLine(.alarm, at: time, reason: .tonightOnly)
    let at = night.date(at: time, in: calendar) ?? .distantPast
    now.tonight = Tonight(night: night, lines: [.init(line, at: at)])
    return now
  }

  @Test func anEarlyStartMovesTonightsAlarm() async {
    _ = await update(someone(18))
    let now = await update(early(someone(21), night, .init(6, 30)))
    #expect(now.nextAlarm == .on(moment(24, 6, 30)))
    let rang = await phone.pass(now.now, to: moment(25, 12), in: calendar)
    #expect(rang == [moment(24, 6, 30), moment(25, 7)])
  }

  @Test func whenTwoThingsMoveOneMorningTheEarlierWins() {
    let answered = evening(.init(once: .init(friday, .init(8))))
    let now = early(answered, friday, .init(6, 15))
    #expect(WakeTimes(now)?.next == moment(26, 6, 15))
    let none = early(evening(.init(once: .init(friday, nil))), friday, .init(6, 15))
    #expect(WakeTimes(none)?.next == moment(26, 6, 15))
  }

  @Test func theirOwnWeekendTimeIsNotTakenForAChangeTonight() {
    let now = early(evening(.init(weekend: .init(9))), friday, .init(8))
    #expect(WakeTimes(now)?.next == moment(26, 9))
  }

  @Test func theCommandsAreKeptAndOthersAreLeftToTheirOwners() {
    let now = moment(25, 13, 20) + 5
    var own = OwnState()
    var kept: [Bool] = []
    kept.append(own.keepAlarm(AlarmCommand.weekends(.init(8)).sent ?? .open(.sleep), at: now))
    kept.append(own.keepAlarm(AlarmCommand.once(friday, nil).sent ?? .open(.sleep), at: now))
    kept.append(own.keepAlarm(.evening(.nap(minutes: 20)), at: now))
    let all = AlarmChoices(
      weekend: .init(8), once: .init(friday, nil, chosen: now), nap: moment(25, 13, 41))
    #expect(own[.alarm] == all)
    kept.append(own.keepAlarm(.evening(.endNap), at: now))
    #expect(own[.alarm]?.nap == nil)
    kept.append(own.keepAlarm(.open(.sleep), at: now))
    kept.append(own.keepAlarm(.evening(.endFreeTime), at: now))
    #expect(kept == [true, true, true, true, false, false])
  }

  @Test func aNapRingsOnceAndLeavesTheMorningAlone() async {
    let end = moment(24, 13, 40)
    let now = await update(snapshot(moment(24, 13, 20), choices: .init(nap: end)))
    #expect(now.napAlarm == .on(end))
    #expect(now.nextAlarm == .on(moment(25, 7)))
    let rang = await phone.pass(now.now, to: moment(25, 12), in: calendar)
    #expect(rang == [end, moment(25, 7)])
    let stopped = await update(snapshot(moment(24, 13, 30)))
    #expect(stopped.napAlarm == nil)
    #expect(await phone.ours == 7)
  }

  @Test func aNapNeedsNoAlarmInThePlan() async {
    let end = moment(24, 13, 40)
    let now = await update(snapshot(moment(24, 13, 20), wake: nil, choices: .init(nap: end)))
    #expect(now.nextAlarm == .noAlarm)
    #expect(now.napAlarm == .on(end))
  }
}
