import Foundation
import Promises
import Trials
import Words

/// A test that runs until its answer is clear has no last day to promise, only its next look.
extension TenDays {
  static func waiting(_ trial: Trial, _ now: Now) -> (title: Phrase, lead: Phrase) {
    if now.onABreak { return (words.paused, words.notCounted) }
    let days = now.daysToLook(trial)
    if (trial.until?.looked ?? 0) > 0 { return (words.notClearYet, words.nextLook(in: days)) }
    return (words.nextLook(on: now.day(in: days)), words.hiddenUntilClear)
  }

  /// The same, in one line of the list.
  static func standing(_ trial: Trial, _ now: Now) -> Phrase {
    if now.onABreak { return words.pausedRow }
    let days = now.daysToLook(trial)
    if (trial.until?.looked ?? 0) > 0 { return words.stillNotClear(in: days) }
    return words.nextLook(on: now.day(in: days))
  }
}

extension Now {
  /// The days of a break aren't counted, so nothing is looked at during one.
  var onABreak: Bool {
    around.paused
      || !around.situation.isDisjoint(with: [.ill, .away, .hardTime, .ramadan, .somethingBig])
  }

  /// Mornings from today to the next look, or to the day it stops whatever is missing.
  func daysToLook(_ trial: Trial) -> Int {
    let calendar = around.calendar
    let looked = trial.until?.looked ?? 0
    let due = max(Numbers.firstLook, looked + Numbers.lookEvery)
    var day = max(around.today, trial.starts)
    var ahead = 0
    while around.today.adding(ahead, in: calendar) < day { ahead += 1 }
    // A day left out has no number, so the count goes on from the next one that has.
    for _ in 0..<Numbers.clearDays {
      if let count = trial.count(on: day, in: calendar) {
        return max(0, ahead + due - count.day + 1)
      }
      day = day.adding(1, in: calendar)
      ahead += 1
    }
    return 0
  }

  func day(in days: Int) -> String { spelled(around.today.adding(days, in: around.calendar)) }
}
