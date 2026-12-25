import Foundation
import Promises
import StandIns
import Testing

@testable import Alarm

/// "Delete everything" with alarms set. None may ring afterwards.
struct DeleteTests {
  let phone = FakePhone()
  let calendar = People.losesTrack.calendar
  let gone = moment(23, 18, 5)

  /// Every kind there is: each week's, a changed morning with the weeks after it, a second one and a nap.
  private func everyKind() -> Snapshot {
    let choices = AlarmChoices(
      weekend: .init(9), once: .init(night, .init(6), chosen: moment(23, 17)), nap: moment(23, 19))
    var now = someone(18, choices: choices)
    now.facts[.bigDay] = Fact(night, source: .told, asOf: now.now)
    return now
  }

  /// The app as it is after: nothing is known of them, and iPhone still allows alarms.
  private func fresh(_ at: Date) -> Snapshot {
    var now = snapshot(at, wake: nil)
    now.usual = nil
    now.plan = nil
    return now
  }

  private func rings(from: Date) async -> [Date] {
    await phone.pass(from, to: moment(23, 12, month: 12, year: 2027), in: calendar)
  }

  @Test func noAlarmRingsAfterwards() async {
    let alarms = Alarms(phone)
    _ = await alarms.update(for: everyKind())
    #expect(await phone.ours > 7)
    #expect(await alarms.deleteAll(at: gone))
    // Opened again: at once, and in the days after.
    for minutes: Double in [1, 60, 3 * 1440] {
      let now = fresh(gone + minutes * 60)
      #expect(now.knowing(await alarms.update(for: now)).nextAlarm != .on(moment(24, 6)))
    }
    #expect(await phone.ours == 0)
    #expect(await rings(from: gone) == [])
    // Another app's alarm isn't ours to take.
    #expect(await phone.held()?.count == 1)
  }

  /// Several pages can ask at once, and one may still be setting alarms when everything is deleted.
  @Test(arguments: 0..<40)
  func anAlarmStillBeingSetGoesToo(_ round: Int) async {
    let alarms = Alarms(phone)
    let old = everyKind()
    async let first = alarms.update(for: old)
    async let isGone = alarms.deleteAll(at: gone)
    async let second = alarms.update(for: old)
    _ = await (first, second)
    #expect(await isGone)
    // Read before, and handed over after.
    #expect(await alarms.update(for: old) == AlarmsHeld(rings: []))
    #expect(await rings(from: gone) == [])
  }

  /// Cut off before the alarms went: opening the app doesn't know what they are, and takes them away
  /// once the new plan can be read.
  @Test func leftoversGoWithTheNewPlan() async {
    _ = await Alarms(phone).update(for: everyKind())
    var now = fresh(gone)
    let nights = (-1...7).map { now.night.adding($0, in: calendar) }
    now.facts[.plannedWakes] = Fact(
      nights.map { PlannedWake($0, usual: nil) }, source: .told, asOf: now.now)
    let held = await Alarms(phone).update(for: now)
    #expect(now.knowing(held).nextAlarm == .noAlarm)
    #expect(await rings(from: gone) == [])
  }

  /// Someone who starts again gets their new alarm, also after setting the clock back.
  @Test(arguments: [60.0, -3600])
  func aNewAlarmIsSetAfterIt(_ seconds: Double) async {
    let alarms = Alarms(phone)
    _ = await alarms.update(for: everyKind())
    _ = await alarms.deleteAll(at: gone)
    let now = snapshot(gone + seconds, wake: .init(8))
    #expect(now.knowing(await alarms.update(for: now)).nextAlarm == .on(moment(24, 8)))
  }
}
