import Foundation
import Promises

/// The weekly look at how it went: the week that just ended, and the one change to offer, if any.
struct Review {
  /// The Sunday night the review is for. It reads the nights before it.
  let night: Night
  /// The same moment's inputs, as of that night.
  let moment: Moment

  /// The latest Sunday, from 6 in the morning, once Saturday night's sleep is in.
  static func sunday(at now: Date, in calendar: Calendar) -> Night? {
    guard let early = calendar.date(byAdding: .hour, value: -6, to: now) else { return nil }
    let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: early)
    let day = Night(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    return day.adding(1 - (parts.weekday ?? 1), in: calendar)
  }

  init?(_ moment: Moment) {
    guard let night = Review.sunday(at: moment.now, in: moment.calendar),
      let started = moment.state.started, night > started
    else { return nil }
    self.night = night
    self.moment =
      night == moment.night
      ? moment
      : Moment(
        state: moment.state, now: moment.now, calendar: moment.calendar, hours: moment.hours,
        records: moment.records, read: moment.read, careful: moment.unreadable,
        asOf: night)
  }

  private var state: State { moment.state }
  private var calendar: Calendar { moment.calendar }

  /// Whether the lock did its part on 5 of the 7 nights before.
  func goodWeek(before sunday: Night) -> Bool {
    let week = moment.records.filter {
      let ago = Clock.nights(from: $0.night, to: sunday)
      return ago >= 1 && ago <= 7
    }
    return Set(week.filter { $0.held && $0.end != .cantTell }.map(\.night)).count
      >= Numbers.goodNights
  }

  private var nightsWithRecords: Int { moment.records.filter { $0.night < night }.count }

  /// Too few locked nights to say anything yet.
  var tooSoon: Bool { nightsWithRecords < Numbers.firstReviewNights }

  /// Sundays in a row with a good week and no change.
  var steadyWeeks: Int {
    guard let started = state.started else { return 0 }
    let since = state.waits.lastChange ?? started
    var count = 0
    var sunday = night
    while sunday > since, sunday > started, goodWeek(before: sunday), count < Numbers.steadyWeeks {
      count += 1
      sunday = sunday.adding(-7, in: calendar)
    }
    return count
  }

  /// Whether falling asleep moved less than a quarter as far as the lock. Nil when it can't be told.
  private func didNotFollow(over days: Int) -> Bool? {
    guard let base = state.moves.baseAsleep, let baseLock = state.moves.baseLock,
      let now = moment.asleep(over: days)
    else { return nil }
    let window = moment.checkNights(days)
    let used = window.compactMap { sleep in
      moment.records.last { $0.night == sleep.night }?.planned.map {
        Double(TimeOfDay(of: $0.lock, in: calendar).minutes(to: baseLock))
      }
    }
    let lockMoved =
      used.isEmpty
      ? Double(state.moves.earlier) : used.reduce(0, +) / Double(used.count)
    return Double(now.minutes(to: base)) < Numbers.followedShare * lockMoved
  }

  /// After 2, 4 and 6 steps. One miss holds the lock for 2 weeks; a second one offers the way back.
  func check() -> State.Moves.Verdict {
    if let verdict = state.moves.verdict, verdict.review == night { return verdict }
    var failed = false
    var holding = false
    let steps = state.moves.steps
    if steps >= Numbers.checkEvery {
      if moment.measures {
        if let until = state.moves.holdUntil {
          if night >= until {
            failed = didNotFollow(over: Numbers.secondCheckNights) ?? false
          } else {
            holding = true
          }
        } else if steps % Numbers.checkEvery == 0,
          didNotFollow(over: Numbers.checkNights) == true
        {
          holding = true
        }
      } else if let sooner = state.moves.sooner, sooner.steps == steps {
        failed = sooner.answer != "sooner"
      } else if steps % Numbers.checkEvery == 0 {
        // Nothing to check it with until they answer.
        holding = true
      }
    }
    return .init(review: night, failed: failed, holding: holding)
  }

  /// What the check leaves behind: a hold begins, or ends when sleep has followed.
  func record(_ verdict: State.Moves.Verdict, in moves: inout State.Moves) {
    guard moment.measures, moves.verdict?.review != night else { return }
    if verdict.holding, moves.holdUntil == nil {
      moves.holdUntil = night.adding(Numbers.holdNights, in: calendar)
    } else if !verdict.holding, !verdict.failed {
      moves.holdUntil = nil
    }
    moves.verdict = verdict
  }
}
