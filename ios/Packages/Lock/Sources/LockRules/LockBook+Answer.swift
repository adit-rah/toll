import Foundation
import Promises

/// What the lock leaves for its widget, which can't ask it.
extension LockBook {
  /// Nil when there's nothing sure to say: the phone and the file don't agree, and the next wake puts
  /// that right, whenever it is. What can't be locked, or hasn't been yet, is said.
  func answer(at now: Date, in calendar: Calendar, isShut: Bool) -> WidgetAnswer? {
    let status = status(at: now, in: calendar, isShut: isShut)
    switch status.state {
    case .overdue, .broken(.filesUnusable): return nil
    default: break
    }
    // A timer's call can be for a moment just ahead, and the widget believes nothing from the future.
    var answer = WidgetAnswer(
      status, from: now - LockNumbers.justBefore,
      trueUntil: nextChange(after: now, status, in: calendar), zone: calendar.timeZone.identifier)
    answer.lastNight = nights.last.flatMap { $0.locked ? $0.planned : nil }
    return answer
  }

  /// The first moment anything in the status could change by itself, whether or not the lock is woken
  /// for it. A little too soon says less than it could, and too late says something wrong.
  private func nextChange(after now: Date, _ status: LockStatus, in calendar: Calendar) -> Date {
    // With no timer they stay open past that time, until something looks.
    let locksAgain = status.hasNoTimerToLock ? nil : unlock?.locksAgain
    var moments: [Date?] = [unlock?.opens, locksAgain, pause?.from, pause?.until]
    if let on = night {
      moments += [on.span.unlock - LockNumbers.morning, on.span.unlock, on.undoUntil]
    }
    moments += daytimeOn.map(\.span.unlock)
    if let next = due(at: now, in: calendar) ?? next(after: now, in: calendar) {
      moments += [
        next.span.lock, next.span.lock + LockNumbers.onTime,
        next.span.unlock - LockNumbers.shortest, next.span.unlock,
      ]
    }
    moments += daytime.map { nextStart(of: $0, after: now, in: calendar) }
    if let tonight {
      // A skip is shown for a day before the lock it's about.
      moments += [tonight.span.lock - 86_400, tonight.span.lock, tonight.span.unlock]
      // One that's instead of a usual lock still to come is shown until that one's end.
      moments += [
        tonight.span.unlock - LockNumbers.shortest, usualAfter(tonight, in: calendar)?.unlock,
      ]
    }
    if case .locked(let locked) = status.state, locked.early, let on = night {
      // Ending an early lock takes a minute, and it can't be ended when another would have begun by then:
      // the usual one, by the times it began with or by new ones, or this one's end.
      let wait = LockNumbers.wait
      var without = self
      without.endEarlyLock()
      // After the clock was set, that one may have begun already. Then it can be ended once it's over.
      let usual =
        without.due(at: now, in: calendar) ?? without.next(after: now, in: calendar)
      moments += [locked.locksAgain, usual?.span.lock, usual?.span.unlock, on.span.unlock]
        .map { $0.map { $0 - wait } }
    }
    moments += seen.map { $0.at + LockNumbers.placeLasts }
    if rules.unlocksAWeek != nil, !counted.isEmpty || !countedByDay.isEmpty {
      // Every week starts at noon.
      let tomorrow = Night(containing: now, in: calendar).adding(1, in: calendar)
      moments.append(tomorrow.date(at: .init(12), in: calendar))
    }
    return moments.compactMap { $0 }.filter { $0 > now }.min() ?? .distantFuture
  }
}
