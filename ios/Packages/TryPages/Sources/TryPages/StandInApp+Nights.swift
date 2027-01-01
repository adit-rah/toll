import Foundation
import Promises
import StandIns

/// The nights behind the moment that's shown.
extension StandInApp {
  /// Last night, locked 14 minutes after its time.
  static func lateNight(_ person: Person, _ scenario: Scenario) -> [NightRecord] {
    let night = Night(
      containing: Snapshot.standIn(person, at: scenario.time).now, in: person.calendar)
    guard let span = span(of: night, person) else { return [] }
    return [
      NightRecord(
        night: night, planned: span, start: .late(minutes: 14), end: .onTime, version: 0)
    ]
  }

  /// Last night as the phone would report it, awake a few minutes before the usual time.
  static func report(_ minutes: Int, of person: Person, in snapshot: inout Snapshot) {
    // In the morning the night that just ended is still the snapshot's own.
    let ended = [0, -1].map { snapshot.night.adding($0, in: person.calendar) }
      .first { span(of: $0, person).map { $0.unlock <= snapshot.now } == true }
    let before = ended ?? snapshot.night.adding(-1, in: person.calendar)
    guard let usual = before.date(at: person.awake, in: person.calendar) else { return }
    let awake = usual.addingTimeInterval(-300)
    let asleep = awake.addingTimeInterval(Double(-60 * minutes))
    let source = Source.measured(nights: 28)
    snapshot.facts[.lastNightMinutes] = Fact(minutes, source: source, asOf: awake)
    snapshot.facts[.lastNight] = Fact(
      Span(lock: asleep, unlock: awake), source: source, asOf: awake)
    // The lock's own record of it, once it's over: the window keeps its light low for a while after.
    guard ended != nil, let span = span(of: before, person),
      !snapshot.nights.contains(where: { $0.night == before })
    else { return }
    snapshot.nights.append(
      NightRecord(night: before, planned: span, start: .onTime, end: .onTime, version: 1))
  }

  private static func span(of night: Night, _ person: Person) -> Span? {
    let lock = person.asleep.adding(-30).rounded(to: 10)
    return night.span(lock: lock, unlock: person.awake, in: person.calendar)
  }
}
