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

  private typealias Usual = (start: Date, end: Date, lock: Date)

  static func tonight(_ now: Snapshot, _ kept: EveningKept) -> DateInterval? {
    tonights(now).flatMap { changed($0, on: now.night, kept) }
  }

  private static func tonights(_ now: Snapshot) -> Usual? {
    guard let line = now.tonight?.lines.first(where: { $0.line.kind == .freeTime }),
      now.tonight?.night == now.night, let end = line.ends, let lock = lock(of: now)
    else { return nil }
    return (line.at, end, lock)
  }

  private static func end(_ usual: Usual, on night: Night, _ kept: EveningKept) -> Date {
    var end = usual.end
    if let change = kept.tonight, change.night == night {
      end += Double(change.added) * 60
      if let ended = change.ended { end = min(end, ended) }
    }
    return min(end, usual.lock)
  }

  private static func changed(_ usual: Usual, on night: Night, _ kept: EveningKept)
    -> DateInterval?
  {
    let end = end(usual, on: night, kept)
    return usual.start < end ? DateInterval(start: usual.start, end: end) : nil
  }

  /// This night's. In the morning `tonight` has moved on to the evening ahead, so it's read from the
  /// plan.
  private static func thisNights(_ now: Snapshot) -> Usual? {
    let night = now.night
    if now.tonight?.night == night { return tonights(now) }
    guard let plan = now.plan else { return nil }
    let lines = night.isWeekend(in: now.calendar) ? plan.weekend ?? plan.lines : plan.lines
    guard let line = lines.first(where: { $0.kind == .freeTime }), let from = line.time,
      let to = line.ends,
      let hours = now.usual?.byWeekday[night.weekday(in: now.calendar)],
      let lock = night.date(at: hours.lock, in: now.calendar),
      let start = night.date(at: from, in: now.calendar),
      let end = night.date(at: to, in: now.calendar)
    else { return nil }
    return (start, end, lock)
  }

  private static func lastEvenings(_ now: Snapshot, _ kept: EveningKept) -> DateInterval? {
    thisNights(now).flatMap { changed($0, on: now.night, kept) }
  }

  /// What there is to write down about this night's. Apps locked before it began leaves none of it.
  static func record(_ now: Snapshot, _ kept: EveningKept) -> EveningKept.FreeEvening? {
    thisNights(now).map {
      .init(
        night: now.night, from: $0.start, to: $0.end,
        ended: max($0.start, end($0, on: now.night, kept)))
    }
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
      let free = lastEvenings(now, kept), free.end <= now.now,
      // In the morning, which for a late lock is the same date the free time was on.
      morning.contains(now.calendar.component(.hour, from: now.now))
    else { return nil }
    return free
  }
}
