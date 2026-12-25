import Foundation
import Promises

/// The earlier app kept someone's sleep, and locked a number of minutes before it and after.
struct Margins: Sendable, Equatable {
  let before: Side
  let after: Side
  /// Some weeks locked earlier or later than usual. The last one still counts for its own week.
  private let moved: [Moved]

  struct Side: Sendable, Equatable {
    let now: Int
    /// What it becomes once apps unlock.
    let next: Int
    fileprivate let past: [Entry]

    fileprivate struct Entry: Sendable, Equatable {
      let night: Date
      let minutes: Int
    }

    init(_ side: Raw) {
      now = max(0, side["minutes"].int ?? 0)
      let held = side["pending"]
      next = held["grows"]["_0"].int ?? held["fixed"]["_0"].int ?? now
      past = side["history"].list.compactMap { entry in
        entry["night"].date.flatMap { night in
          entry["minutes"].int.map { Entry(night: night, minutes: $0) }
        }
      }
    }

    func minutes(on night: Date) -> Int {
      past.isEmpty ? now : past.last { $0.night <= night }?.minutes ?? 0
    }
  }

  private struct Moved: Sendable, Equatable {
    let night: Date
    let week: Int?
    let offset: Int
  }

  init(_ file: Raw) {
    before = Side(file["gap"])
    after = Side(file["after"])
    moved = file["timing"]["history"].list.compactMap { entry in
      entry["night"].date.map {
        Moved(
          night: $0, week: entry["hold"]["start"].text.flatMap(Self.week),
          offset: entry["hold"]["offset"].int ?? 0)
      }
    }
  }

  /// Minutes before and after sleep on this night, with the week's own move. `changed` is with what
  /// was waiting for apps to unlock.
  func minutes(on night: Night, changed: Bool, in calendar: Calendar) -> (before: Int, after: Int) {
    guard let day = night.date(at: TimeOfDay(12), in: calendar).map(calendar.startOfDay) else {
      return changed ? (before.next, after.next) : (before.now, after.now)
    }
    let week = Self.week(night.year, night.month, night.day)
    let move = moved.last { $0.night <= day }.flatMap { $0.week == week ? $0.offset : nil } ?? 0
    let was = changed ? before.next : before.minutes(on: day)
    return (max(0, was - move), changed ? after.next : after.minutes(on: day))
  }

  /// When it locked for these times of sleep. A start moved back past midnight is a day earlier, and
  /// it was never longer than a day less 15 minutes.
  static func hours(_ rule: EarlierLock.Rule, before: Int, after: Int) -> EarlierLock.Rule {
    let length = (rule.end.minutes - rule.start.minutes + 1440) % 1440
    let room = max(0, 1440 - 15 - length)
    let lead = max(0, min(before, room))
    let start = rule.start.adding(-lead)
    return EarlierLock.Rule(
      days: start.minutes > rule.start.minutes
        ? Set(rule.days.map { ($0 + 5) % 7 + 1 }) : rule.days,
      start: start, end: rule.end.adding(max(0, min(after, room - lead))))
  }

  /// "2026-11-16".
  private static func week(_ text: String) -> Int? {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    return parts.count == 3 ? week(parts[0], parts[1], parts[2]) : nil
  }

  /// Whole weeks from Monday to Sunday.
  private static func week(_ year: Int, _ month: Int, _ day: Int) -> Int {
    let y = month <= 2 ? year - 1 : year
    let era = (y >= 0 ? y : y - 399) / 400
    let yoe = y - era * 400
    let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
    // Day 0 of this count is a Wednesday.
    let days = era * 146_097 + yoe * 365 + yoe / 4 - yoe / 100 + doy + 2
    return days >= 0 ? days / 7 : (days - 6) / 7
  }
}
