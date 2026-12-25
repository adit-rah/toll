import Foundation
import Promises

/// Which night is on, which comes next, and when each locks and unlocks.
extension LockBook {
  struct Due: Equatable {
    var night: Night
    var span: Span
  }

  var isSetUp: Bool { usual != nil && apps.data != nil }

  /// A night's own lock, before anyone changed it.
  func usualSpan(_ night: Night, in calendar: Calendar) -> Span? {
    usual?.byWeekday[night.weekday(in: calendar)].flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)?.capped
    }
  }

  /// The lock that's due now, on or not.
  func due(at now: Date, in calendar: Calendar) -> Due? {
    let today = Night(containing: now, in: calendar)
    // A night can run past noon, so yesterday's may still be on. Tonight's can start before noon.
    return [today.adding(-1, in: calendar), today, today.adding(1, in: calendar)]
      .compactMap { left(of: $0, at: now, in: calendar) }
      .filter { $0.span.contains(now) }
      .min { $0.span.lock < $1.span.lock }
  }

  /// The next lock after now. A week and a day covers someone who locks one night a week.
  func next(after now: Date, in calendar: Calendar) -> Due? {
    let today = Night(containing: now, in: calendar)
    var best: Due?
    var from = today.adding(-1, in: calendar)
    if let pause, let until = pause.until, until > now {
      from = max(from, Night(containing: until, in: calendar).adding(-1, in: calendar))
    }
    let first = tonight.map { [$0.night] } ?? []
    for night in first + (0...9).lazy.map({ from.adding($0, in: calendar) }) {
      guard let found = left(of: night, at: now, in: calendar), found.span.lock > now else {
        continue
      }
      // Only the night after can still lock sooner than this one.
      if let best, night > best.night { return best.span.lock <= found.span.lock ? best : found }
      if best.map({ found.span.lock < $0.span.lock }) ?? true { best = found }
    }
    return best
  }

  /// What's still to come of a night's lock, with a pause taken out. Nil when nothing is.
  private func left(of night: Night, at now: Date, in calendar: Calendar) -> Due? {
    let chosen = tonight.flatMap { $0.night == night ? $0 : nil }
    if chosen?.isSkipped == true { return nil }
    guard let span = chosen?.span ?? usualSpan(night, in: calendar), span.unlock > now,
      !isOver(span)
    else { return nil }
    guard let pause, pause.from < span.unlock, pause.until.map({ span.lock < $0 }) ?? true,
      chosen.map({ $0.at < pause.at }) ?? true
    else { return Due(night: night, span: span) }
    // Paused only for the start of it: it locks from there on.
    guard let until = pause.until, until < span.unlock else { return nil }
    return Due(night: night, span: Span(lock: until, unlock: span.unlock))
  }

  /// It would have begun before the last one ended. After a flight, or with new times, two can overlap,
  /// and apps that unlocked don't lock again for the second.
  private func isOver(_ span: Span) -> Bool { ended.map { span.lock <= $0.at } ?? false }

  /// The night a change is about: tonight, skipped or paused or not, or else the next with a lock.
  func target(at now: Date, in calendar: Calendar) -> Due? {
    let today = Night(containing: now, in: calendar)
    for night in [today, today.adding(1, in: calendar)] {
      let chosen = tonight.flatMap { $0.night == night ? $0.span : nil }
      guard let span = chosen ?? usualSpan(night, in: calendar), span.unlock > now,
        !isOver(span)
      else { continue }
      if night == today || pause?.covers(now) == true || tonight?.night == night {
        return Due(night: night, span: span)
      }
    }
    return next(after: now, in: calendar)
  }

  // MARK: Places

  /// They're somewhere else, as far as anyone knows. Not knowing never keeps a lock away.
  func isAway(from place: UUID?, at now: Date) -> Bool {
    guard let place, let last = seen.last(where: { $0.id == place }) else { return false }
    let age = now.timeIntervalSince(last.at)
    return !last.isInside && age >= 0 && age < LockNumbers.placeLasts
  }

  func isAwayTonight(at now: Date) -> Bool {
    rules.onlyAtHome && isAway(from: home?.id, at: now)
  }

  // MARK: The week

  /// 5-minute unlocks left in the week that starts on Monday at noon. Nil is no limit. While only a
  /// daytime lock is on, it's the number for those.
  func unlocksLeft(at now: Date, in calendar: Calendar) -> Int? {
    let isDay = night == nil && !daytimeOn.isEmpty
    return rules.unlocksAWeek.map {
      max(0, $0 - thisWeek(isDay ? countedByDay : counted, at: now, in: calendar).count)
    }
  }

  func thisWeek(_ counted: [Date], at now: Date, in calendar: Calendar) -> [Date] {
    guard !counted.isEmpty else { return [] }
    let night = Night(containing: now, in: calendar)
    let monday = night.adding(-((night.weekday(in: calendar) + 5) % 7), in: calendar)
    return counted.filter { Night(containing: $0, in: calendar) >= monday }
  }
}
