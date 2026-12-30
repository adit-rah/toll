import Alarm
import Foundation
import Pages
import Promises

/// Apps open with an alarm that's earlier than the usual unlock for one morning. They never open later
/// than usual for an alarm, and the lock takes this only before it starts.
extension Mornings {
  static func unlock(_ night: Night, with time: TimeOfDay?, _ now: Snapshot) -> [PageStep] {
    guard now.lock.state == .open, now.lock.tonight != .skipped, let span = now.lock.span,
      Night(containing: span.lock, in: now.calendar) == night,
      let hours = now.usual?.nearest(to: night.weekday(in: now.calendar)),
      let usual = night.span(lock: hours.lock, unlock: hours.unlock, in: now.calendar)
    else { return [] }
    func end(_ time: TimeOfDay?) -> Date? {
      time.flatMap { night.span(lock: hours.lock, unlock: $0, in: now.calendar)?.unlock }
    }
    let before = now.own[.alarm]?.once
    // An unlock an earlier choice here brought forward, rather than an early start or the like.
    let isOurs =
      span.unlock < usual.unlock && before?.night == night && end(before?.time) == span.unlock
    var unlock = span.unlock
    if let wanted = end(time), wanted < usual.unlock, wanted < span.unlock || isOurs {
      unlock = wanted
    } else if isOurs {
      unlock = usual.unlock
    }
    guard unlock != span.unlock else { return [] }
    let command: LockCommand =
      unlock == usual.unlock && span.lock == usual.lock
      ? .useUsualTonight : .tonight(Span(lock: span.lock, unlock: unlock))
    if case .refused = now.would?(command) { return [] }
    return [.send(.lock(command))]
  }

  /// A time for every morning drops the one chosen for a single morning, and its unlock with it.
  static func usualUnlock(_ now: Snapshot) -> [PageStep] {
    now.own[.alarm]?.once.map { unlock($0.night, with: nil, now) } ?? []
  }
}
