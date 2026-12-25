import Foundation
import Promises

/// One wake-up alarm. They set it, so it counts toward no limit, and the lock never changes it:
/// skipping, pausing and being ill leave it alone.
public struct WakeAlarm: Sendable, Equatable, Identifiable {
  public let id: UUID
  public let at: Date
  /// For the sleep that may be under way: one already set for it is left as it is.
  public let leave: Bool

  public init(night: Night, second: Bool, at: Date, leave: Bool = false) {
    // The night and the minute, so a moved alarm is a new one and can be set before the old goes.
    let minute = UInt32(truncatingIfNeeded: Int(at.timeIntervalSince1970 / 60))
    let byte = { (shift: Int) in UInt8(truncatingIfNeeded: minute >> shift) }
    id = UUID(
      uuid: (
        0x57, 0x41, 0x4B, 0x45, byte(24), byte(16), byte(8), byte(0), 0x80, second ? 1 : 0,
        UInt8(night.year >> 8 & 0xFF), UInt8(night.year & 0xFF), UInt8(night.month),
        UInt8(night.day), 0, 0
      ))
    self.at = at
    self.leave = leave
  }

  public static func isOurs(_ id: UUID) -> Bool {
    let bytes = id.uuid
    return (bytes.0, bytes.1, bytes.2, bytes.3) == (0x57, 0x41, 0x4B, 0x45)
  }

  /// Which morning an alarm is for, whatever its time.
  public struct Morning: Hashable, Sendable {
    let second: UInt8
    let date: [UInt8]

    init(_ id: UUID) {
      let bytes = id.uuid
      second = bytes.9
      date = [bytes.10, bytes.11, bytes.12, bytes.13]
    }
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
  /// The alarms still to ring, from the plan's alarm line: last night's, if it hasn't yet, and a week
  /// ahead. Nil is "can't tell", with no plan to read: what's set stays set, so nobody oversleeps over
  /// a damaged file.
  public static func plan(for snapshot: Snapshot) -> [WakeAlarm]? {
    if snapshot.allowed[.alarms] == false { return [] }
    guard snapshot.allowed[.alarms] == true, let plan = snapshot.plan else { return nil }
    return (-1..<Numbers.nightsAhead).flatMap { offset -> [WakeAlarm] in
      let night = snapshot.night.adding(offset, in: snapshot.calendar)
      guard let at = time(of: night, plan, snapshot), at > snapshot.now else { return [] }
      let leave = offset < 0
      var alarms = [WakeAlarm(night: night, second: false, at: at, leave: leave)]
      if snapshot.facts.value(.bigDay, at: snapshot.now) == night {
        let again = at.addingTimeInterval(Numbers.secondAlarmMinutes * 60)
        alarms.append(WakeAlarm(night: night, second: true, at: again, leave: leave))
      }
      return alarms
    }
  }

  private static func time(of night: Night, _ plan: Plan, _ snapshot: Snapshot) -> Date? {
    let calendar = snapshot.calendar
    let weekend = night.isWeekend(in: calendar) ? plan.weekend : nil
    let line = (weekend ?? plan.lines).first { $0.kind == .alarm }
    // Tonight's own changes, such as an early start, move tonight's alarm.
    let tonight = snapshot.tonight.flatMap { $0.night == night ? $0 : nil }
    let moment = tonight?.lines.first { $0.line.kind == .alarm }
    return moment?.at ?? line?.time.flatMap { wake($0, after: night, snapshot) }
  }

  /// The morning, or for someone who sleeps by day the afternoon, that follows a night's lock.
  private static func wake(_ time: TimeOfDay, after night: Night, _ snapshot: Snapshot) -> Date? {
    let calendar = snapshot.calendar
    guard let hours = snapshot.usual?.byWeekday[night.weekday(in: calendar)] else {
      return night.date(at: time, in: calendar)
    }
    return night.span(lock: hours.lock, unlock: time, in: calendar)?.unlock
  }

  /// Brings iPhone's alarms up to date. The caller's one way in.
  @discardableResult
  public static func update(_ clock: any AlarmClock, for snapshot: Snapshot) async -> Bool {
    guard let alarms = plan(for: snapshot) else { return true }
    // A time that looks past, as after travel, may still be ahead on the alarm already set.
    var underWay: Set<Morning> = []
    if let plan = snapshot.plan, snapshot.allowed[.alarms] == true {
      for offset in [-1, 0] {
        let night = snapshot.night.adding(offset, in: snapshot.calendar)
        if let at = time(of: night, plan, snapshot), at <= snapshot.now {
          underWay.insert(Morning(WakeAlarm(night: night, second: false, at: at).id))
          underWay.insert(Morning(WakeAlarm(night: night, second: true, at: at).id))
        }
      }
    }
    return await set(alarms, on: clock, underWay: underWay)
  }

  /// Makes iPhone's list match, touching only alarms made here, and setting each new one before the
  /// old one goes. False if one was refused, so no page says an alarm is on when it isn't.
  public static func set(
    _ alarms: [WakeAlarm], on clock: any AlarmClock, underWay: Set<Morning> = []
  ) async -> Bool {
    let have = await clock.waiting().filter(isOurs)
    var all = true
    for alarm in alarms {
      let old = have.filter { Morning($0) == Morning(alarm.id) }
      if alarm.leave && !old.isEmpty { continue }
      if !old.contains(alarm.id), !(await clock.schedule(alarm)) {
        all = false
        continue
      }
      for id in old where id != alarm.id { await clock.cancel(id) }
    }
    let wanted = Set(alarms.map { Morning($0.id) })
    for id in have where !wanted.contains(Morning(id)) && !underWay.contains(Morning(id)) {
      await clock.cancel(id)
    }
    return all
  }
}
