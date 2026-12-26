import Foundation
import Promises

extension State {
  /// Ramadan as they set it, and what to put back after.
  struct Fasting: Codable, Sendable, Equatable {
    var times: Ramadan
    /// The lock's hours from before it took Ramadan's.
    var before: UsualHours?
    var onTheLock = false
  }
}

extension Planner {
  /// Times they set. The lock takes them the evening before the first day, or now if that has come.
  func fast(_ times: Ramadan, at now: Date) async -> PlanAnswer {
    let tooLate: Bool = read(at: now) {
      $0.night >= times.first.adding(Numbers.ramadanDays - 1, in: $0.calendar)
    }
    guard !tooLate else { return .notApplied(.tooLate) }
    guard times.suhoor.minutes < times.backToSleep.minutes,
      times.backToSleep.minutes < times.up.minutes
    else { return .notApplied(.tooShort) }
    if let why = await endRamadan(at: now) { return .notApplied(why) }
    read(at: now) {
      $0.endHeld(.ramadan)
      $0.state.ramadan = .init(times: times)
      $0.state.situations.append(
        .init(
          raw: Situation.ramadan.rawValue, from: times.first.adding(-1, in: $0.calendar),
          to: times.first.adding(Numbers.ramadanDays - 1, in: $0.calendar)))
    }
    guard let refusal = await ramadanStep(at: now) else { return .done }
    read(at: now) {
      $0.endHeld(.ramadan)
      $0.state.ramadan = nil
    }
    return .notApplied(refusal)
  }

  /// Puts Ramadan's hours on the lock when they're due, and the old ones back when it's over. Nil
  /// when the lock took everything, or nothing was due.
  @discardableResult
  func ramadanStep(at now: Date) async -> LockAnswer.Refusal? {
    let due: (State.Fasting, begin: Bool, over: Bool)? = read(at: now) { moment in
      guard let fasting = moment.state.ramadan else { return nil }
      let first = fasting.times.first
      return (
        fasting, moment.night >= first.adding(-1, in: moment.calendar),
        moment.night >= first.adding(Numbers.ramadanDays - 1, in: moment.calendar)
      )
    }
    guard let (fasting, begin, over) = due else { return nil }
    if over {
      // Refused, it's all still here, and the next look tries again.
      return await endRamadan(at: now)
    }
    guard begin, !fasting.onTheLock else { return nil }
    let times = fasting.times
    let before = lock.usual()
    let night = UsualHours(every: .init(lock: times.lock, unlock: times.suhoor))
    let back = DaytimeLock(
      id: Ramadan.secondLockID, name: times.secondLockName, weekdays: Set(1...7),
      from: times.backToSleep, to: times.up)
    for command in [LockCommand.setUsual(night), .saveDaytime(back)] {
      guard case .refused(let why, _) = await lock.send(command, at: now) else { continue }
      if command != .setUsual(night), let before { _ = await lock.send(.setUsual(before), at: now) }
      return why
    }
    read(at: now) {
      $0.state.ramadan?.before = before
      $0.state.ramadan?.onTheLock = true
    }
    return nil
  }

  /// The old plan comes back whole. When the lock won't take all of it, everything is kept, to try
  /// again, and the answer says why.
  func endRamadan(at now: Date) async -> LockAnswer.Refusal? {
    let fasting: State.Fasting? = read(at: now) { $0.state.ramadan }
    guard let fasting else { return nil }
    if fasting.onTheLock {
      let back = fasting.before.map { [LockCommand.setUsual($0)] } ?? []
      for command in back + [.deleteDaytime(Ramadan.secondLockID)] {
        if case .refused(let why, _) = await lock.send(command, at: now) { return why }
      }
    }
    read(at: now) {
      $0.state.ramadan = nil
      $0.endHeld(.ramadan)
    }
    return nil
  }
}
