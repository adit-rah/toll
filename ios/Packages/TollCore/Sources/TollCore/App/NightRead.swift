import Foundation

/// Last night read against the person's own usual night (D130): nothing to answer, since asking
/// "How did you sleep?" made the person do the work. From Health's sleep only: how long they slept,
/// when they fell asleep and when they woke, each against the middle of their own recent nights.
/// Never against a norm, and never a score. Without enough of their own nights, nothing is said.
public struct NightRead: Equatable, Sendable {
  public var way: SleepTrends.Way
  /// "Better than your usual night".
  public var title: String
  /// "40 min more sleep · asleep 25 min earlier", or that all three were near usual.
  public var detail: String
  public var spoken: String

  init?(night: Date, history: [PastNight], calendar: Calendar, config: TollConfig = .defaults) {
    let rules = config.trends
    guard let last = history.last(where: { $0.night == night })?.slept, last.wake > last.onset
    else { return nil }
    func fromNoon(_ date: Date, _ night: Date) -> Double {
      let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: night) ?? night
      return date.timeIntervalSince(noon) / 60
    }
    let before = history.filter { $0.night < night && $0.slept != nil }.suffix(rules.usualNights)
    guard before.count >= rules.minUsual else { return nil }
    let usual = before.compactMap { past in past.slept.map { (past.night, $0) } }
    let sleep = Double(last.minutes) - Stats.median(usual.map { Double($0.1.minutes) })
    let onset =
      fromNoon(last.onset, night) - Stats.median(usual.map { fromNoon($0.1.onset, $0.0) })
    let wake = fromNoon(last.wake, night) - Stats.median(usual.map { fromNoon($0.1.wake, $0.0) })

    var score = 0
    var reasons: [String] = []
    if abs(sleep) >= rules.readSleepMinutes {
      score += sleep > 0 ? 1 : -1
      reasons.append(Copy.Read.sleep(sleep))
    }
    if abs(onset) >= rules.readOnsetMinutes {
      score += onset < 0 ? 1 : -1
      reasons.append(Copy.Read.onset(onset))
    }
    // A wake far from usual either way counts against the night: a steady wake is the anchor.
    if abs(wake) >= rules.readWakeMinutes {
      score -= 1
      reasons.append(Copy.Read.wake(wake))
    }
    way = score > 0 ? .toward : score < 0 ? .away : .steady
    title = Copy.Read.title(way)
    detail = reasons.isEmpty ? Copy.Read.allNear : Copy.Read.joined(reasons)
    spoken = "\(title). \(detail)."
  }
}
