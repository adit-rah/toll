import Foundation
import Promises

/// A run of nights looked back over: a calendar month, or the 4 weeks before day 28. Like a week,
/// it counts only what was written down, and nights they were ill are left out of the count.
public struct Month: Sendable, Equatable {
  public let known: Int
  public let locked: Int
  public let ill: Int
  /// The weeknight lock time at the start and at the end. Both nil when it moved and moved back.
  public let lockWas: TimeOfDay?
  public let lockIs: TimeOfDay?

  public init(_ past: [PastNight], nights: [Night], ill: [Night], calendar: Calendar) {
    let range = Set(nights)
    let unwell = Set(ill).intersection(range)
    let records = past.filter { range.contains($0.night) }
      .sorted { $0.night < $1.night }.compactMap(\.record).filter { $0.start != .cantTell }
    let counted = records.filter { !unwell.contains($0.night) }
    known = counted.count
    locked = counted.count(where: \.locked)
    self.ill = unwell.count
    // Weekends may have hours of their own, which would read as the lock moving.
    let times = counted.filter { !$0.night.isWeekend(in: calendar) }.compactMap { record in
      record.planned.map {
        let parts = calendar.dateComponents([.hour, .minute], from: $0.lock)
        return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
      }
    }
    let stayed = Set(times).count == 1
    let moved = times.first != times.last
    lockWas = stayed || moved ? times.first : nil
    lockIs = stayed || moved ? times.last : nil
  }

  /// Only a stretch that went well is counted out loud.
  public var lockWentWell: Bool {
    known >= Numbers.firstReviewNights && locked * 7 >= known * Numbers.goodNights
  }
  /// Fewer nights than a week say nothing about a month.
  public var isEnough: Bool { known + ill >= 7 }

  /// The nights of the 4 weeks before this one.
  public static func fourWeeks(before night: Night, calendar: Calendar) -> [Night] {
    (-Numbers.window..<0).map { night.adding($0, in: calendar) }
  }

  /// The nights of the last month that is over.
  public static func last(before night: Night, calendar: Calendar) -> [Night] {
    let end = night.adding(-night.day, in: calendar)
    return (0..<end.day).map { end.adding(-$0, in: calendar) }.reversed()
  }
}
