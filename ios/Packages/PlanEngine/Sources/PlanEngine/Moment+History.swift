import Foundation
import Promises

/// What goes on the list of what changed: what it was, what it became, when and why.
extension Moment {
  mutating func note(
    _ what: PlanEvent.What, before: TimeOfDay? = nil, after: TimeOfDay? = nil,
    why: PlanEvent.Why? = nil
  ) {
    state.history.append(.init(at: now, what: what, before: before, after: after, why: why))
  }

  func time(of kind: PlanLineKind) -> TimeOfDay? { plan()?.line(kind)?.time }

  /// The time an offered change starts from, and the one it goes to. Read before it's applied.
  func times(of change: PlanChange) -> (before: TimeOfDay?, after: TimeOfDay?) {
    let tonight = hours?.byWeekday[night.weekday(in: calendar)]?.lock
    return switch change {
    case .earlier(let lock), .lockSooner(let lock), .lockLater(let lock), .goBack(let lock):
      (weeknight?.lock, lock)
    case .oneWeekday(let day, let lock): (hours?.byWeekday[day]?.lock, lock)
    case .weekends(let lock, _): (hours?.byWeekday[6]?.lock, lock)
    case .steadyMornings(let wake, _): (weeknight?.unlock, wake)
    case .lateEvent(let lock): (tonight, TimeOfDay(of: lock, in: calendar))
    case .earlyStart(let span): (tonight, TimeOfDay(of: span.lock, in: calendar))
    case .clocksChange: (nil, nil)
    }
  }

  /// Hears an answer, and lists the lines it added or took out of a plan already under way.
  mutating func heard(_ question: PlanQuestion, _ values: [String]) {
    // Only answers that say nothing about anyone's health: others may look on at the list.
    let listed: [PlanQuestion] = [.coffee, .wakes, .keepsUp]
    guard state.started != nil, listed.contains(question) else { return hear(question, values) }
    let old = plan()?.lines ?? []
    hear(question, values)
    let new = plan()?.lines ?? []
    for line in new where !old.contains(where: { $0.kind == line.kind }) {
      note(.added(line.kind), after: line.time, why: .answered(question))
    }
    // What "What keeps you up?" takes out could say someone has trouble sleeping.
    guard question != .keepsUp else { return }
    for line in old where !new.contains(where: { $0.kind == line.kind }) {
      note(.removed(line.kind), before: line.time, why: .answered(question))
    }
  }

  /// Times they gave themselves moved the lock.
  mutating func noteOwnTimes(since old: UsualHours) {
    guard let new = hours, let was = old.weeknight, let week = new.weeknight else { return }
    if was.lock != week.lock {
      note(.byHand(.lock, week.lock), before: was.lock, after: week.lock, why: .theyChose)
    }
    if was.unlock != week.unlock {
      note(.byHand(.unlock, week.unlock), before: was.unlock, after: week.unlock, why: .theyChose)
    }
    if let friday = new.byWeekday[6], friday != week, friday != old.byWeekday[6] {
      note(
        .changed(.weekends(lock: friday.lock, unlock: friday.unlock)),
        before: old.byWeekday[6]?.lock, after: friday.lock, why: .theyChose)
    }
  }
}
