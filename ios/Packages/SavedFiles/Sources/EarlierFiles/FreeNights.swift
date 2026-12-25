import Foundation
import Promises

/// Whether the earlier app had stopped locking because its free nights were over. It wrote that down when
/// it woke, and the update may come before it did, so it's worked out again from what it knew.
struct FreeNights: Sendable, Equatable {
  static let count = 7

  private let saidOver: Bool
  private let isBought: Bool
  private let start: Date?
  private let ended: Date?
  private let skipped: Int
  private let isMonthly: Bool

  init(_ trial: Raw) {
    let monthly = trial["subscription"]
    saidOver = trial["entitled"].bool == false
    isBought = trial["purchased"].bool == true
    isMonthly = monthly.value != nil
    start = trial["start"].date
    ended = isMonthly ? monthly["ended"].date : trial["ended"].date
    skipped = trial["skipped"].list.count
  }

  func areOver(at now: Date, usual: UsualHours?, in calendar: Calendar) -> Bool {
    if saidOver { return true }
    if isBought { return false }
    if let ended, ended <= now { return true }
    guard !isMonthly, let start, start < now else { return false }
    var night = Night(containing: start, in: calendar).adding(-1, in: calendar)
    var used = -skipped
    // Hours one night a week take the longest, with every skip there could be.
    for _ in 0..<7 * (Self.count + skipped + 1) where used < Self.count {
      let hours = usual?.byWeekday[night.weekday(in: calendar)]
      let span = hours.flatMap { night.span(lock: $0.lock, unlock: $0.unlock, in: calendar) }
      if let span, span.unlock > start, span.unlock <= now { used += 1 }
      night = night.adding(1, in: calendar)
    }
    return used >= Self.count
  }
}
