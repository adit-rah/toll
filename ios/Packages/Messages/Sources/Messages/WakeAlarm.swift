import Foundation
import Promises

/// One wake-up alarm. They set it, so it counts toward no limit, and the lock never changes it:
/// skipping, pausing and being ill leave it alone.
public struct WakeAlarm: Sendable, Equatable, Identifiable {
  public let id: UUID
  public let at: Date

  public init(night: Night, second: Bool, at: Date) {
    // Built from the night, so planning twice gives the same alarm, and ours can be told apart.
    id = UUID(
      uuid: (
        0x57, 0x41, 0x4B, 0x45, 0, 0, 0x40, 0, 0x80, 0, UInt8(night.year >> 8 & 0xFF),
        UInt8(night.year & 0xFF), UInt8(night.month), UInt8(night.day), 0, second ? 1 : 0
      ))
    self.at = at
  }

  public static func isOurs(_ id: UUID) -> Bool {
    let bytes = id.uuid
    return (bytes.0, bytes.1, bytes.2, bytes.3) == (0x57, 0x41, 0x4B, 0x45)
  }
}

/// iPhone's alarms, as much of them as is needed.
public protocol AlarmClock: Sendable {
  /// Those still to ring. One that is ringing now isn't listed, so nothing here silences it.
  func waiting() async -> [UUID]
  func schedule(_ alarm: WakeAlarm) async -> Bool
  func cancel(_ id: UUID) async
}

extension WakeAlarm {
  /// The alarms for the next week of mornings, from the plan's alarm line. Nil is "can't tell",
  /// with no plan to read: what's set stays set, so nobody oversleeps over a damaged file.
  public static func plan(for snapshot: Snapshot) -> [WakeAlarm]? {
    if snapshot.allowed[.alarms] == false { return [] }
    guard snapshot.allowed[.alarms] == true, let plan = snapshot.plan else { return nil }
    let calendar = snapshot.calendar
    let first = snapshot.night
    return (0..<Numbers.nightsAhead).flatMap { offset -> [WakeAlarm] in
      let night = first.adding(offset, in: calendar)
      let weekend = night.isWeekend(in: calendar) ? plan.weekend : nil
      let line = (weekend ?? plan.lines).first { $0.kind == .alarm }
      // Tonight's own changes, such as an early start, move tonight's alarm.
      let tonight = snapshot.tonight.flatMap { $0.night == night ? $0 : nil }
      let moment = tonight?.lines.first { $0.line.kind == .alarm }
      guard
        let at = moment?.at ?? line?.time.flatMap({ wake($0, after: night, snapshot) }),
        at > snapshot.now
      else { return [] }
      var alarms = [WakeAlarm(night: night, second: false, at: at)]
      if snapshot.facts.value(.bigDay, at: snapshot.now) == night {
        alarms.append(
          WakeAlarm(
            night: night, second: true, at: at.addingTimeInterval(Numbers.secondAlarmMinutes * 60)))
      }
      return alarms
    }
  }

  /// The morning, or for someone who sleeps by day the afternoon, that follows a night's lock.
  private static func wake(_ time: TimeOfDay, after night: Night, _ snapshot: Snapshot) -> Date? {
    let calendar = snapshot.calendar
    guard let hours = snapshot.usual?.byWeekday[night.weekday(in: calendar)] else {
      return night.date(at: time, in: calendar)
    }
    return night.span(lock: hours.lock, unlock: time, in: calendar)?.unlock
  }

  /// Makes iPhone's list match the plan, touching only alarms made here. False if one was refused,
  /// so no page says an alarm is on when it isn't.
  public static func set(_ alarms: [WakeAlarm], on clock: any AlarmClock) async -> Bool {
    let have = await clock.waiting().filter(isOurs)
    let wanted = Set(alarms.map(\.id))
    for id in have where !wanted.contains(id) { await clock.cancel(id) }
    var all = true
    // An alarm keeps its id when its time moves, so each is taken off and set again, one by one.
    for alarm in alarms {
      if have.contains(alarm.id) { await clock.cancel(alarm.id) }
      if !(await clock.schedule(alarm)) { all = false }
    }
    return all
  }
}
