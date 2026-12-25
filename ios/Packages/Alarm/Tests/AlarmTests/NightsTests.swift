import Foundation
import Promises
import StandIns
import Testing

@testable import Alarm

/// After any of these there's one alarm, at the right time.
struct NightsTests {
  let phone = FakePhone()
  let calendar = People.losesTrack.calendar

  private func update(_ now: Snapshot) async -> Snapshot {
    now.knowing(await Alarms(phone).update(for: now))
  }

  @Test func oneRepeatingAlarmForEachDayAndSettingTwiceChangesNothing() async {
    let now = await update(someone(18))
    let first = await phone.alarms
    #expect(now.nextAlarm == .on(moment(24, 7)))
    #expect(await phone.ours == 7)
    _ = await update(someone(18))
    #expect(await phone.alarms == first)
  }

  @Test func aRestartKeepsIt() async {
    _ = await update(someone(18))
    // Nothing is kept in the app's memory: only iPhone's list and the plan come back.
    let after = await update(someone(23, 55))
    #expect(after.nextAlarm == .on(moment(24, 7)))
    #expect(await phone.ours == 7)
  }

  @Test func aMonthWithoutTheAppStillWakesThemOnceEachMorning() async {
    let now = await update(someone(18, weekend: .init(8)))
    let rang = await phone.pass(now.now, to: now.after(days: 30, .init(18)), in: calendar)
    #expect(rang.count == 30)
    for ring in rang {
      let weekend = [1, 7].contains(calendar.component(.weekday, from: ring))
      #expect(now.clock(ring) == TimeOfDay(weekend ? 8 : 7))
    }
  }

  /// The clocks go forward on March 14, 2027 and back on November 7, both Sundays.
  @Test(arguments: [Night(year: 2027, month: 3, day: 12), Night(year: 2027, month: 11, day: 5)])
  func aClockChangeKeepsTheTime(_ start: Night) async {
    let now = await update(someone(18, on: start))
    let end = start.adding(5, in: calendar).date(at: .init(18), in: calendar) ?? now.now
    let rang = await phone.pass(now.now, to: end, in: calendar)
    #expect(rang.count == 5)
    #expect(rang.allSatisfy { now.clock($0) == TimeOfDay(7) })
    let after = await update(snapshot(end))
    #expect(after.nextAlarm == .on(after.nextWanted))
  }

  @Test func inAnotherTimeZoneItRingsByTheClockThere() async {
    let home = await update(someone(18))
    var there = People.losesTrack
    there.timeZone = "Europe/London"
    let landed = moment(24, 1)
    var now = snapshot(landed, person: there)
    // Read before iPhone was asked again, the page doesn't take the old answer for a yes.
    now.facts = home.facts
    #expect(now.nextAlarm == .setYourOwn(now.nextWanted, .notSet))
    // The app never opened there, and it still rings at 7:00 am.
    let rang = await phone.pass(landed, to: landed + 86_400, in: there.calendar)
    #expect(rang.map(now.clock) == [TimeOfDay(7)])
    let after = await update(now)
    #expect(after.nextAlarm == .on(after.nextWanted))
    #expect(await phone.ours == 7)
  }

  @Test func aPhoneThatWasOffOvernightRingsTheNextMorning() async {
    let now = await update(someone(18))
    let off = await phone.pass(now.now, to: moment(24, 9), in: calendar, off: true)
    #expect(off == [])
    let on = await update(snapshot(moment(24, 9)))
    #expect(on.nextAlarm == .on(moment(25, 7)))
    let rang = await phone.pass(on.now, to: moment(25, 9), in: calendar)
    #expect(rang == [moment(25, 7)])
  }

  @Test func aTimeChangedLateInTheEveningIsTheOnlyOne() async {
    _ = await update(someone(18))
    let now = await update(someone(23, 58, wake: .init(6, 30)))
    #expect(now.nextAlarm == .on(moment(24, 6, 30)))
    let rang = await phone.pass(now.now, to: moment(24, 12), in: calendar)
    #expect(rang == [moment(24, 6, 30)])
  }

  @Test func aBigDayHasASecondAlarmFiveMinutesOnAndOnlyThatDay() async {
    var big = someone(18)
    big.facts[.bigDay] = Fact(night, source: .told, asOf: big.now)
    _ = await update(big)
    let rang = await phone.pass(big.now, to: moment(26, 12), in: calendar)
    #expect(rang == [moment(24, 7), moment(24, 7, 5), moment(25, 7), moment(26, 7)])
    _ = await update(snapshot(moment(26, 12)))
    #expect(await phone.ours == 7)
  }

  /// Every hour for a week, for people who sleep at any hour of the day.
  @Test(arguments: 0..<24)
  func openingTheAppNeverDropsOrDoublesAnAlarm(_ lockHour: Int) async {
    let lock = TimeOfDay(lockHour, 30)
    let wake = lock.adding(8 * 60)
    var at = moment(23, 12, 7)
    let alarms = Alarms(phone)
    for _ in 0..<(24 * 8) {
      let now = snapshot(at, wake: wake, lock: lock)
      let read = now.knowing(await alarms.update(for: now))
      #expect(read.nextAlarm == .on(now.nextWanted))
      await phone.pass(at, to: at + 3600, in: calendar)
      at += 3600
    }
    let rang = await phone.rung
    #expect(rang.count == 8)
    #expect(rang.allSatisfy { someone(18).clock($0) == wake })
  }

  @Test func whatTheLockIsDoingChangesNothing() async {
    let usual = WakeTimes(someone(18))?.alarms()
    let states: [LockState] = [
      .notSetUp(.access), .broken(.accessOff), .broken(.filesUnusable), .skipped, .away,
      .paused(.ill, until: nil), .locked(Locked(since: moment(23, 17))),
      .unlocked(.urgent, locksAgain: moment(23, 19)), .overdue(since: moment(23, 17)),
    ]
    for state in states {
      var now = someone(18)
      now.lock = LockStatus(state, span: nil, apps: 0, unlocksLeft: 0, version: 1)
      #expect(WakeTimes(now)?.alarms() == usual)
      now.usual = nil
      #expect(WakeTimes(now)?.alarms() == usual, "with no lock times at all")
    }
  }
}

extension Snapshot {
  var nextWanted: Date { WakeTimes(self)?.next ?? .distantPast }
}
