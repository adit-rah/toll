import Foundation
import Promises

/// Tonight's free time. The plan says when it usually is; this is what's left of it after their taps
/// and the lock. Every time here is a moment, so midnight and a clock change need nothing special.
enum FreeTime {
  static let choices = [10, 20, 30]

  /// The next lock that night, by whichever of the lock and the plan says sooner. Free time never
  /// runs past it, and locking early ends it.
  static func lock(of now: Snapshot) -> Date? {
    let planned = now.tonight?.lines.first { $0.line.kind == .lock }?.at
    var real: Date?
    if case .locked(let locked) = now.lock.state { real = locked.since }
    if let span = now.lock.span, Night(containing: span.lock, in: now.calendar) == now.night {
      real = min(real ?? span.lock, span.lock)
    }
    return [planned, real].compactMap { $0 }.min()
  }

  static func tonight(_ now: Snapshot, _ kept: EveningKept) -> DateInterval? {
    guard let line = now.tonight?.lines.first(where: { $0.line.kind == .freeTime }),
      now.tonight?.night == now.night, var end = line.ends, let lock = lock(of: now)
    else { return nil }
    if let change = kept.tonight, change.night == now.night {
      end += Double(change.added) * 60
      if let ended = change.ended { end = min(end, ended) }
    }
    end = min(end, lock)
    return line.at < end ? DateInterval(start: line.at, end: end) : nil
  }

  /// What may be added now: only while it's on, and only what ends by the lock.
  static func offered(_ now: Snapshot, _ kept: EveningKept) -> [Int] {
    guard let free = tonight(now, kept), let lock = lock(of: now),
      free.start <= now.now, now.now < free.end
    else { return [] }
    return choices.filter { free.end.addingTimeInterval(Double($0) * 60) <= lock }
  }

  /// Nothing is asked about free time of someone the app has nothing to suggest to.
  static let notAsked: Situation = [
    .justTheLock, .shifts, .newBaby, .hardTime, .ill, .away, .somethingBig, .ramadan,
  ]

  private static let morning = 5..<12

  /// Last evening's, to ask about once: the morning after, until noon.
  static func toAskAbout(_ now: Snapshot, _ kept: EveningKept) -> DateInterval? {
    guard !kept.neverAsk, kept.answered != now.night, now.situation.isDisjoint(with: notAsked),
      let free = tonight(now, kept), free.end <= now.now,
      // In the morning, which for a late lock is the same date the free time was on.
      morning.contains(now.calendar.component(.hour, from: now.now))
    else { return nil }
    return free
  }
}
