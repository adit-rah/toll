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

  /// `zoneChanged` is the last night the clock of the place changed.
  public init(
    _ past: [PastNight], nights: [Night], ill: [Night], zoneChanged: Night? = nil,
    calendar: Calendar
  ) {
    let range = Set(nights)
    let unwell = Set(ill).intersection(range)
    let records = past.filter { range.contains($0.night) }
      .sorted { $0.night < $1.night }.compactMap(\.record).filter {
        // A night nothing was due on says nothing about the lock. One they skipped does.
        $0.start != .cantTell && ($0.start != .notDue || $0.whyNotDue == .skipped)
      }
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
    // A record keeps the moment it locked and not where, so a stretch with a move in it has times
    // that can't be read back.
    let travelled = zoneChanged.map { change in nights.first.map { change >= $0 } == true } == true
    let was = Self.settled(Array(times.prefix(Numbers.monthEnds)))
    let now = Self.settled(Array(times.suffix(Numbers.monthEnds)))
    // Moved and moved back reads as neither.
    let back = was == now && times.count { $0 != was } > times.count / 5
    let known = !travelled && !back && was != nil && now != nil
    lockWas = known ? was : nil
    lockIs = known ? now : nil
  }

  /// The lock time of a few nights running: what most of them had. Nil when there's no such time, or
  /// the last two of them have already left it.
  private static func settled(_ times: [TimeOfDay]) -> TimeOfDay? {
    let counts = Dictionary(times.map { ($0, 1) }, uniquingKeysWith: +)
    return counts.first { $0.value * 2 > times.count }?.key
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
