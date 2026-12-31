import Foundation
import Promises

/// One thing that's coming, or that's going on now.
struct Coming: Equatable {
  enum What: Equatable {
    case line(PlanLineKind)
    /// A daytime lock, by its name.
    case daytime(String)
    /// What was written last night for today, and how many of it are left to do.
    case tasks(Int)
  }

  let what: What
  let at: Date
  /// Set for what goes on for a while.
  var ends: Date?
  /// Nobody gives a time to go outside while it may still be dark.
  var hasTime = true

  func isOn(at now: Date) -> Bool { at <= now && now < (ends ?? at) }
}

/// The one rule for home's list: the next three things, soonest first.
extension Snapshot {
  /// All of them. A thing leaves the list as its time comes, or when it's over if it lasts a while.
  /// Nothing is listed for a day after the evening ahead, because a line gives a time and no day.
  func coming() -> [Coming] {
    let locks = locksThisEvening
    // The lock's own times, whatever the plan hoped for.
    let nights = locks.map {
      [Coming(what: .line(.lock), at: $0.lock), Coming(what: .line(.unlock), at: $0.unlock)]
    }
    // This morning's, and not the morning after the lock.
    let outside = outside.flatMap { one in locks.map { one.at < $0.lock } ?? true ? [one] : nil }
    return
      (todaysTasks + daytimeAhead + (outside ?? [])
      + evening(before: locks) + (nights ?? []))
      .filter { $0.at > now || $0.isOn(at: now) }
      .sorted { $0.at < $1.at }
  }

  /// The evening that's ahead, or still going on after midnight.
  private var thisEvening: Night {
    let tonight = tonight.flatMap { $0.next(after: now) == nil ? nil : $0.night }
    return min(tonight ?? eveningAhead, eveningAhead)
  }

  /// The evening of this calendar day.
  var eveningAhead: Night {
    night.adding(hour(of: now) < 12 ? 1 : 0, in: calendar)
  }

  /// The night's lock, if it's still to come and starts this evening.
  private var locksThisEvening: Span? {
    guard lock.outlook.willLock, let span = lock.span, span.lock > now, !locksAnotherDay else {
      return nil
    }
    return span
  }

  /// The next lock isn't this evening's, so its time can't be said without its day.
  var locksAnotherDay: Bool { lock.span != nil && lockNight > eveningAhead }

  private func evening(before locks: Span?) -> [Coming] {
    let night = locks == nil ? thisEvening : lockNight
    // As they've changed it tonight, not only as the plan has it.
    let free = freeTime.flatMap { free in
      now < free.end && Night(containing: free.start, in: calendar) == night
        ? Coming(what: .line(.freeTime), at: free.start, ends: free.end) : nil
    }
    return (free.map { [$0] } ?? [])
      + lines(of: night, before: locks?.lock).compactMap { moment in
        switch moment.line.kind {
        case .lock, .unlock, .alarm, .goOutside: return nil
        case .dimLights, .reminder: if locks == nil { return nil }
        case .tomorrowsTasks: if !shows(.tasks) { return nil }
        case .freeTime: if free != nil { return nil }
        case .lastCoffee: break
        }
        return Coming(what: .line(moment.line.kind), at: moment.at)
      }
  }

  /// `tonight` still holds last night's lines until its unlock time, also for someone who's up before.
  private func lines(of night: Night, before lock: Date?) -> [Tonight.Moment] {
    if let tonight, tonight.night == night { return tonight.lines }
    guard let plan else { return [] }
    let lines = night.isWeekend(in: calendar) ? plan.weekend ?? plan.lines : plan.lines
    let lock =
      lock ?? lines.first { $0.kind == .lock }?.time.flatMap { night.date(at: $0, in: calendar) }
    return lines.compactMap { line in
      guard let time = line.time, var at = night.date(at: time, in: calendar) else { return nil }
      // A morning's coffee comes before the evening's lock, not after it.
      if let lock, at > lock,
        let before = night.adding(-1, in: calendar).date(at: time, in: calendar)
      {
        at = before
      }
      return .init(line, at: at)
    }
  }

  /// A daytime lock that comes before the night's is named, so it's no surprise.
  private var daytimeAhead: [Coming] {
    guard let next = lock.next, next.daytime != nil,
      next.starts.timeIntervalSince(now) < Numbers.soonSeconds
    else { return [] }
    return [Coming(what: .daytime(next.name), at: next.starts)]
  }

  private var todaysTasks: [Coming] {
    let left = tasksForToday.count { !$0.done }
    guard left > 0, shows(.tasks) else { return [] }
    // For the whole day, so they stand first.
    return [Coming(what: .tasks(left), at: .distantPast, ends: .distantFuture)]
  }
}
