import Foundation
import Promises
import StandIns
import Testing

@testable import Alarm

/// One morning changed days ahead, then a flight. The alarms are matched again whenever one is stopped.
struct WokenTests {
  let phone = FakePhone()
  let calendar = People.losesTrack.calendar
  /// The night before Saturday, December 26.
  let friday = Night(year: 2026, month: 12, day: 25)

  private var london: Calendar {
    var there = calendar
    there.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
    return there
  }

  /// Chosen on Tuesday in Toronto. On Thursday the 7:00 alarm is stopped in London.
  private func fly(with time: TimeOfDay?) async {
    let alarms = Alarms(phone)
    let choices = AlarmChoices(once: .init(friday, time))
    let tuesday = Night(year: 2026, month: 12, day: 22)
    _ = await alarms.update(for: someone(15, on: tuesday, choices: choices))
    let stopped = london.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 7))
    _ = await alarms.update(for: there(stopped ?? .distantPast, choices))
  }

  private func there(_ now: Date, _ choices: AlarmChoices) -> Snapshot {
    let here = snapshot(now, choices: choices)
    return Snapshot(
      now: now, calendar: london, lock: here.lock, usual: here.usual, plan: here.plan,
      sky: .toronto, allowed: [.alarms: true], own: here.own)
  }

  private func hours(_ day: Int, _ month: Int, _ year: Int) async -> [Int] {
    let parts = DateComponents(year: year, month: month, day: day)
    let from = london.date(from: parts) ?? .distantPast
    return await phone.pass(from, to: from + 86_400, in: london)
      .map { london.component(.hour, from: $0) }
  }

  @Test(arguments: [TimeOfDay(9), nil])
  func thatMorningAndTheWeeksAfterItRingByTheClockOfWhereTheyAre(_ time: TimeOfDay?) async {
    await fly(with: time)
    #expect(await hours(26, 12, 2026) == (time == nil ? [] : [9]))
    #expect(await hours(2, 1, 2027) == [7])
  }

  /// Stopped once more after that Saturday, the day repeats for good again.
  @Test func onceItIsOverTheDayRepeatsAgain() async {
    await fly(with: nil)
    let sunday = london.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 7))
    let choices = AlarmChoices(once: .init(friday, nil))
    _ = await Alarms(phone).update(for: there(sunday ?? .distantPast, choices))
    #expect(await hours(3, 4, 2027) == [7])
  }
}
