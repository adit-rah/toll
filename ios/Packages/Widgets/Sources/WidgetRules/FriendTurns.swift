import Foundation
import Promises

/// Who shows on the Friends widget, and when. The people pinned stay, whoever wrote today comes
/// first, and the last place changes during the day, often enough that everyone has a turn. From a
/// few hours before the lock it settles, and after it, it stands still.
public enum FriendTurns {
  public static func shown(
    _ friends: [FriendsWidgetNote.Entry], places: Int, at now: Date, in calendar: Calendar,
    usual: UsualHours?
  ) -> [FriendsWidgetNote.Entry] {
    let wrote = friends.filter { $0.note.map { now < $0.until } == true }
    // With more pinned than places, they can't all stay, so the last place is everyone's.
    let pinned = friends.filter(\.pinned)
    let held = Array(pinned.count > places ? pinned.prefix(max(0, places - 1)) : pinned[...])
    let waiting = (wrote + friends.filter { !contains(wrote, $0) }).filter { !contains(held, $0) }
    var chosen = held + waiting.prefix(max(0, places - held.count))
    // Only a place that no pin or note holds changes hands.
    if let last = chosen.last, waiting.count > places - held.count, !contains(held, last),
      !contains(wrote, last), let day = day(at: now, in: calendar, usual: usual)
    {
      let kept = chosen.dropLast()
      let rest = friends.filter { !contains(Array(kept), $0) && !contains(held, $0) }
      let turn = Int(now.timeIntervalSince(day.lowerBound) / slot(rest.count, day))
      chosen[chosen.count - 1] = rest[turn % rest.count]
    }
    return chosen.filter { contains(wrote, $0) } + chosen.filter { !contains(wrote, $0) }
  }

  private static func contains(
    _ some: [FriendsWidgetNote.Entry], _ friend: FriendsWidgetNote.Entry
  ) -> Bool {
    some.contains { $0.id == friend.id }
  }

  /// The moments at which who shows may change, around this one.
  public static func changes(
    _ friends: [FriendsWidgetNote.Entry], places: Int, from now: Date, to end: Date,
    in calendar: Calendar, usual: UsualHours?
  ) -> [Date] {
    var moments = friends.flatMap { [$0.note?.until, $0.goToBedUntil].compactMap { $0 } }
    let rest = max(0, friends.count - places + 1)
    for offset in -1...1 {
      guard let at = calendar.date(byAdding: .day, value: offset, to: now),
        let day = day(on: at, in: calendar, usual: usual)
      else { continue }
      moments += [day.lowerBound, day.upperBound]
      guard friends.count > places, rest > 0 else { continue }
      let slot = slot(rest, day)
      moments += stride(from: slot, to: day.upperBound.timeIntervalSince(day.lowerBound), by: slot)
        .map { day.lowerBound.addingTimeInterval($0) }
    }
    return Set(moments.filter { $0 > now && $0 < end }).sorted()
  }

  /// How long one turn lasts: about 2 hours, shorter when more people need one before it settles.
  private static func slot(_ waiting: Int, _ day: ClosedRange<Date>) -> TimeInterval {
    let length = day.upperBound.timeIntervalSince(day.lowerBound)
    return max(60, min(Numbers.friendTurn, length / Double(max(1, waiting))))
  }

  /// The part of the day in which turns are taken, when this moment is in it.
  private static func day(at now: Date, in calendar: Calendar, usual: UsualHours?)
    -> ClosedRange<Date>?
  {
    let day = day(on: now, in: calendar, usual: usual)
    return day.flatMap { $0.lowerBound <= now && now < $0.upperBound ? $0 : nil }
  }

  /// From this date's unlock time until it settles before that evening's lock.
  private static func day(on date: Date, in calendar: Calendar, usual: UsualHours?)
    -> ClosedRange<Date>?
  {
    let weekday = calendar.component(.weekday, from: date)
    let hours = usual?.byWeekday[weekday]
    let unlock = hours?.unlock ?? Numbers.morningWithoutTimes
    let lock = hours?.lock ?? Numbers.lockWithoutTimes
    let start = calendar.date(
      bySettingHour: unlock.hour, minute: unlock.minute, second: 0, of: date)
    var end = calendar.date(bySettingHour: lock.hour, minute: lock.minute, second: 0, of: date)
    // A lock after midnight is the end of this day.
    if let early = end, let start, early <= start {
      end = calendar.date(byAdding: .day, value: 1, to: early)
    }
    guard let start, let end else { return nil }
    let settles = end.addingTimeInterval(-Numbers.friendsSettle)
    return settles > start ? start...settles : nil
  }
}
