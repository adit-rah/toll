import Foundation
import Promises

extension EveningKept {
  /// Looking back compares two weeks, and a review can be opened some days late.
  private static let nightsKept = 21

  /// Holds the plan's free time when it differs from the last one held. True if it did.
  mutating func note(_ now: Snapshot) -> Bool {
    guard let plan = now.plan else { return false }
    func hours(_ lines: [PlanLine]) -> Hours? {
      lines.first { $0.kind == .freeTime }.flatMap { line in
        line.time.flatMap { from in line.ends.map { Hours(from: from, to: $0) } }
      }
    }
    let week = hours(plan.lines)
    let weekend = hours(plan.weekend ?? plan.lines)
    let last = usual.last
    guard last == nil || last?.week != week || last?.weekend != weekend else { return false }
    // A change made once tonight's had begun holds from tomorrow.
    let night = now.night
    let tonight = night.isWeekend(in: now.calendar) ? last?.weekend : last?.week
    let begun = tonight.flatMap { night.date(at: $0.from, in: now.calendar) }.map { now.now >= $0 }
    let since = begun == true ? night.adding(1, in: now.calendar) : night
    let oldest = night.adding(-Self.nightsKept, in: now.calendar)
    var held = usual.filter { $0.since < since }
    held.append(Usual(since: since, week: week, weekend: weekend))
    // One from before the oldest night is still needed while it's the one in force then.
    while held.count > 1, held[1].since <= oldest { held.removeFirst() }
    usual = held
    return true
  }
}

extension FreeTime {
  /// Each past night the lock wrote down: what was set aside, up to when apps shut. A night from
  /// before anything was held, or away or ill, isn't known and isn't listed.
  static func past(_ now: Snapshot, _ kept: EveningKept) -> [FreeNight] {
    now.nights.filter { $0.night < now.night }.sorted { $0.night < $1.night }.compactMap {
      record in
      let night = record.night
      guard record.whyNotDue != .ill, record.whyNotDue != .away,
        let usual = kept.usual.last(where: { $0.since <= night })
      else { return nil }
      let hours = night.isWeekend(in: now.calendar) ? usual.weekend : usual.week
      guard let hours, let from = night.date(at: hours.from, in: now.calendar),
        var end = night.date(at: hours.to, in: now.calendar)
      else { return FreeNight(night, minutes: 0) }
      if let change = kept.change(on: night) {
        end += Double(change.added) * 60
        if let ended = change.ended { end = min(end, ended) }
      }
      if let shut = shut(record) { end = min(end, shut) }
      return FreeNight(night, minutes: max(0, Int(end.timeIntervalSince(from) / 60)))
    }
  }

  /// When apps shut, or were to: free time never runs past it. Nil when nothing was due.
  private static func shut(_ record: NightRecord) -> Date? {
    guard let lock = record.planned?.lock else { return nil }
    switch record.start {
    case .early(let minutes): return lock.addingTimeInterval(Double(-minutes * 60))
    case .onTime, .firstUse, .late, .cantTell: return lock
    case .notDue, .never: return nil
    }
  }
}
