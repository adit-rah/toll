import Foundation
import Promises

extension State {
  /// Their shifts, and what to put back after.
  struct Working: Codable, Sendable, Equatable {
    var shifts: Shifts
    /// The lock's hours from before it took the shifts'. Nil when it never did.
    var before: UsualHours?
  }
}

extension State {
  /// The lock has Ramadan's hours or the shifts' on it, with others to put back.
  var holdsTheLock: Bool { ramadan?.onTheLock == true || working?.before != nil }

  /// New hours to put back, in place of the ones kept. Under Ramadan's, the shifts' stay between.
  mutating func keepForAfter(_ hours: UsualHours) {
    if working?.before != nil {
      working?.before = hours
    } else if ramadan?.onTheLock == true {
      ramadan?.before = hours
    }
  }
}

extension Planner {
  /// A lock time set by hand while other times hold the lock is still theirs once those end. Only
  /// the lock: the morning time there is suhoor or a shift's end. A daytime one is a shift's too.
  func keepByHand(lock time: TimeOfDay, at now: Date) {
    let after: UsualHours? = read(at: now) {
      let kept = $0.state.working?.before ?? $0.state.ramadan?.before
      guard !time.isInDay || $0.state.answers.sleepsInDay == true, $0.state.holdsTheLock,
        var hours = kept, let week = hours.weeknight
      else { return nil }
      for (day, held) in hours.byWeekday where held == week {
        hours.byWeekday[day]?.lock = time
        hours.byWeekday[day]?.byHand = true
      }
      return hours
    }
    // Times the lock wouldn't take would leave Ramadan or shifts unable to end.
    guard let after else { return }
    if case .refused = lock.would(.setUsual(after), at: now) { return }
    read(at: now) { $0.state.keepForAfter(after) }
  }

  /// The lock follows each day's shift. Asked each day instead, it's left as it is.
  func work(_ shifts: Shifts, at now: Date) async -> PlanAnswer {
    var hours: UsualHours?
    if !shifts.byWeekday.isEmpty {
      var days: [Int: UsualHours.Hours] = [:]
      for day in 1...7 {
        guard let kind = shifts.byWeekday[day], let sleep = shifts.times[kind] else {
          return .notApplied(.notSetUp)
        }
        days[day] = .init(
          lock: sleep.asleep.adding(-Numbers.lockBeforeSleep), unlock: sleep.awake)
      }
      hours = UsualHours(byWeekday: days)
    } else if !shifts.askEachDay {
      return .notApplied(.notSetUp)
    }
    // Times they set for some weeks give way to the ones they work by.
    if let why = await endRamadan(at: now) { return .notApplied(why) }
    var before: UsualHours? = read(at: now) { $0.state.working?.before }
    if let hours {
      let held = lock.usual()
      if case .refused(let why, _) = await lock.send(.setUsual(hours), at: now) {
        return .notApplied(why)
      }
      before = before ?? held
    }
    let kept = before
    read(at: now) {
      $0.state.working = .init(shifts: shifts, before: kept)
      $0.set(.shifts, true)
    }
    return .done
  }

  /// The old plan comes back whole. When the lock won't take the old hours they're kept, to try
  /// again, and the answer says why.
  func endShifts(at now: Date) async -> LockAnswer.Refusal? {
    let found: (working: State.Working?, onRamadan: Bool) = read(at: now) {
      ($0.state.working, $0.state.ramadan?.onTheLock == true)
    }
    if let before = found.working?.before {
      // While Ramadan's times are on the lock, these are what comes back after them.
      if found.onRamadan {
        read(at: now) { $0.state.ramadan?.before = before }
      } else {
        if case .refused(let why, _) = await lock.send(.setUsual(before), at: now) { return why }
      }
    }
    read(at: now) { $0.state.working = nil }
    return nil
  }
}
