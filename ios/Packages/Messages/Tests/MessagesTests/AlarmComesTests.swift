import Foundation
import Promises
import StandIns
import Testing

@testable import Messages

/// Whether an alarm comes is what iPhone holds, never the time the plan wanted.
struct AlarmComesTests {
  /// Apps unlock at 7. Their alarm is for `rings`, or there's none.
  private func at(_ time: TimeOfDay, rings: TimeOfDay?) -> Snapshot {
    var snapshot = rich(time, lock: .init(23), wake: .init(7))
    let calendar = snapshot.calendar
    let nights = (-1...7).map { snapshot.night.adding($0, in: calendar) }
    snapshot.facts[.plannedWakes] = Fact(
      nights.map { PlannedWake($0, usual: rings) }, source: .told, asOf: snapshot.now)
    let held = rings.map { time in nights.compactMap { $0.date(at: time, in: calendar) } } ?? []
    snapshot.facts[.alarmsHeld] = Fact(AlarmsHeld(rings: held), source: .told, asOf: snapshot.now)
    return snapshot
  }

  private func line(_ snapshot: Snapshot) -> String? {
    messenger().message(for: snapshot)?.message.id
  }

  @Test func theNightLineMakesWayForAnAlarmThatComes() {
    // 4.30 is within 90 minutes of an alarm at 5.30, and not of the unlock at 7.
    #expect(line(at(.init(4, 30), rings: nil)) == "cant-sleep")
    #expect(line(at(.init(4, 30), rings: .init(5, 30))) == "locked")
    #expect(line(at(.init(3), rings: .init(5, 30))) == "cant-sleep")
  }

  @Test func saturdaysAlarmIsSpokenOfOnlyWhenOneWouldRing() {
    var snapshot = rich(.init(18), Night(year: 2026, month: 12, day: 25))
    #expect(Recipe.saturdayAlarm.message(in: messenger().context(snapshot)) != nil)
    snapshot.facts[.alarmsHeld] = Fact(AlarmsHeld(rings: []), source: .told, asOf: snapshot.now)
    #expect(Recipe.saturdayAlarm.message(in: messenger().context(snapshot)) == nil)
  }
}
