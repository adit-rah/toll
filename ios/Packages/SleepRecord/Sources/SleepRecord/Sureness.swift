import Foundation
import Promises

/// Whether a night's two ends are what happened, or only where the data stops. A night with an end
/// that isn't sure is left out whole: unknown, never short.
enum Sureness {
  /// `others` is every writer's sleeps, and `beds` the stretches something says they were in bed.
  static func sure(
    _ nights: [Sleep], others: [Sleep], beds: [SleepSample], calendar: (String) -> Calendar
  ) -> [Sleep] {
    let places = places(nights, calendar: calendar)
    let week = places.filter { !$0.weekend }
    let weekend = places.filter(\.weekend)
    let edges = places.map { place -> Bool in
      let sleep = place.sleep
      if sleep.typed { return true }
      let alike = place.weekend ? weekend : week
      let group = alike.count >= Numbers.enoughAlike ? alike : places
      var early = false
      var late = false
      if places.count >= Numbers.enoughToJudge {
        early = place.end < least(group.map(\.end))
        late = -place.start < least(group.map { -$0.start })
      }
      early =
        early
        || beds.contains {
          $0.start < sleep.end && $0.end.timeIntervalSince(sleep.end) > Numbers.stillInBed
        }
      func vouched(_ edge: KeyPath<Sleep, Date>) -> Bool {
        others.contains {
          $0.source != sleep.source && $0.start < sleep.end && sleep.start < $0.end
            && abs($0[keyPath: edge].timeIntervalSince(sleep[keyPath: edge])) <= Numbers.agree
        }
      }
      return (!early || vouched(\.end)) && (!late || vouched(\.start))
    }
    let sure = zip(places, edges).filter(\.1).map(\.0.sleep)
    let few = Double(sure.count) < Double(nights.count) * Numbers.sureShare
    return nights.count >= Numbers.enoughToJudge && few ? [] : sure
  }

  /// A night's two ends in minutes on the clock, counted from the middle of everyone's beginnings,
  /// so that midnight and noon are nothing special.
  private struct Place {
    let sleep: Sleep
    let start: Int
    let end: Int
    let weekend: Bool
  }

  private static func places(_ nights: [Sleep], calendar: (String) -> Calendar) -> [Place] {
    let clocks = nights.map { sleep -> (Sleep, Int, Int, Bool) in
      let calendar = calendar(sleep.zone)
      func minute(_ date: Date) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
      }
      let weekend = Night(containing: sleep.start, in: calendar).isWeekend(in: calendar)
      return (sleep, minute(sleep.start), minute(sleep.end), weekend)
    }
    let angles = clocks.map { Double($0.1) / 1440 * 2 * .pi }
    let mean = atan2(angles.map { sin($0) }.reduce(0, +), angles.map { cos($0) }.reduce(0, +))
    let middle = Int((mean / (2 * .pi) * 1440).rounded())
    return clocks.map { sleep, start, end, weekend in
      let from = ((start - middle + 720) % 1440 + 1440) % 1440 - 720
      return Place(
        sleep: sleep, start: from, end: from + (end - start + 1440) % 1440, weekend: weekend)
    }
  }

  /// The least an edge may be without looking cut. `values` are turned so that cutting lowers them.
  private static func least(_ values: [Int]) -> Int {
    let sorted = values.sorted()
    func at(_ q: Double) -> Int { sorted[Int((Double(sorted.count - 1) * q).rounded())] }
    let middle = at(0.5)
    let room = Int(Double(at(Numbers.farthest) - middle) * Numbers.reach)
    return middle - max(Numbers.shortOfUsual, room)
  }
}
