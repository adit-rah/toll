import Alarm
import Foundation
import Promises

/// The plan's alarm and iPhone's list, as they'd be when everything goes well: iPhone takes every alarm
/// it's allowed to.
struct StandInAlarms: TryPart {
  private var time: TimeOfDay?
  private var own = OwnState()

  init(_ scenario: Scenario, at begins: Date) {
    if scenario.hasAlarm { keep(.plan(.setLine(.alarm, .init(7), ends: nil)), at: begins) }
  }

  mutating func keep(_ command: AppCommand, at now: Date) {
    _ = own.keepAlarm(command, at: now)
    switch command {
    case .plan(.setLine(.alarm, let time, _)): self.time = time
    case .plan(.remove(.alarm)): time = nil
    default: break
    }
  }

  func show(in now: inout Snapshot) {
    let nights = (-1...7).map { now.night.adding($0, in: now.calendar) }
    now.own = own
    now.facts[.plannedWakes] = Fact(
      nights.map { PlannedWake($0, usual: time) }, source: .told, asOf: now.now)
    guard now.allowed[.alarms] == true, let times = WakeTimes(now) else { return }
    let rings = nights.compactMap(times.ring) + [times.nap].compactMap { $0 }
    now.facts[.alarmsHeld] = Fact(
      .init(rings: rings.filter { $0 > now.now }), source: .told, asOf: now.now)
  }
}
