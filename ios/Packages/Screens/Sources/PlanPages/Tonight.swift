import Foundation
import Promises

/// What each line will really do next. The rows, the reasons and "Next" all read this, so they
/// can't differ. No time is worked out here: each is tonight's, or the coming day's own.
extension Snapshot {
  func line(_ kind: PlanLineKind) -> PlanLine? { plan?.line(kind).map(shown) }

  func shown(_ line: PlanLine) -> PlanLine {
    let coming = comingSpan
    if let moment = tonight?.lines.first(where: { $0.line.kind == line.kind }),
      coming == nil || moment.at > now
    {
      // The two the lock carries out are said as it holds them.
      let locks = line.kind == .lock || line.kind == .unlock
      return PlanLine(
        line.kind, at: locks ? timeOfDay(moment.at) : moment.line.time,
        ends: moment.ends.map(timeOfDay) ?? moment.line.ends, reason: moment.line.reason,
        byHand: line.byHand)
    }
    guard let coming else { return line }
    let weekend = Night(containing: coming.lock, in: calendar).isWeekend(in: calendar)
    let usual = (weekend ? plan?.weekend : nil)?.first { $0.kind == line.kind } ?? line
    let held: TimeOfDay? =
      switch line.kind {
      case .lock: timeOfDay(coming.lock)
      case .unlock: timeOfDay(coming.unlock)
      default: usual.time
      }
    return PlanLine(
      line.kind, at: held, ends: usual.ends, reason: usual.reason, byHand: usual.byHand)
  }

  /// The lock's next night, once the one tonight's lines belong to is over.
  private var comingSpan: Span? {
    guard let tonight, let span = lock.span, span.lock > now,
      Night(containing: span.lock, in: calendar) > tonight.night
    else { return nil }
    return span
  }

  /// Whether this night is a weekend's, for the times someone usually falls asleep.
  var isWeekendNight: Bool {
    let night =
      comingSpan.map { Night(containing: $0.lock, in: calendar) } ?? tonight?.night
    return night?.isWeekend(in: calendar) ?? false
  }

  var asleepTime: TimeOfDay? {
    let weekend = isWeekendNight ? facts.value(.asleepWeekend, at: now) : nil
    return weekend ?? facts.value(.asleep, at: now)
  }
}
