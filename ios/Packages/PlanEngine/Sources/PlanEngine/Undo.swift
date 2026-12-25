import Foundation
import Promises

/// What the last change to a line replaced, kept only until something else is asked of the plan.
/// Taking it back leaves no entry for either, since nothing came of it.
struct Undo {
  let kind: PlanLineKind
  let before: State
  let hours: UsualHours?
  /// How long the history was once the change was on it.
  let entries: Int
}

extension Planner {
  /// Runs a change to one line and remembers what it replaced, if anything did change.
  func remembering(
    _ kind: PlanLineKind, at now: Date, _ change: () async -> PlanAnswer
  ) async -> PlanAnswer {
    let before: State = read(at: now) { $0.state }
    let hours = lock.usual()
    let answer = await change()
    let entries = read(at: now) { $0.state.history.count }
    if entries > before.history.count {
      remember(Undo(kind: kind, before: before, hours: hours, entries: entries))
    }
    return answer
  }

  func undo(_ last: Undo?, at now: Date) async -> PlanAnswer {
    guard let last, read(at: now, { $0.state.history.count }) == last.entries else {
      return .expired
    }
    if let hours = last.hours, hours != lock.usual() {
      if case .refused(let why, _) = await lock.send(.setUsual(hours), at: now) {
        return .notApplied(why)
      }
    }
    read(at: now) {
      let kind = last.kind
      $0.state.own[kind.rawValue] = last.before.own[kind.rawValue]
      $0.state.removed = last.before.removed
      $0.state.added = last.before.added
      $0.state.earlyWake = last.before.earlyWake
      $0.state.moves = last.before.moves
      $0.state.waits.lockByHand = last.before.waits.lockByHand
      $0.state.waits.handLock = last.before.waits.handLock
      $0.state.waits.wakeByHand = last.before.waits.wakeByHand
      $0.state.history = last.before.history
    }
    return .done
  }
}
