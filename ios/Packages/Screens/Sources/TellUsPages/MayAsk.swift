import BadNightPages
import Foundation
import Promises
import SafetyCheck

extension FactKey where Value == Bool {
  /// They said they slept badly. The messages' own name for it.
  static var calledBad: Self { .init("lastNight.calledBad") }
}

/// Whether we may ask someone anything now. Never at night, never after a bad night, and never someone
/// whose life has enough in it already. What they come to tell us themselves waits for none of this.
extension TellUs {
  static func mayAsk(_ now: Snapshot) -> Bool {
    !isNight(now) && !wasBad(now) && isLeftToAsk(now)
  }

  /// Tells the messages what the pages know, so that home doesn't ask after a bad night either.
  public static func tellMessages(_ now: inout Snapshot) {
    guard now.own[.roughDay]?.isOn(now) == true else { return }
    now.facts[.calledBad] = Fact(true, source: .told, asOf: now.now)
  }

  private static func wasBad(_ now: Snapshot) -> Bool {
    now.situation.contains(.veryShortNight)
      || now.facts.value(.lastNightMinutes, at: now.now).map { $0 < Numbers.shortNight } == true
      || now.own[.roughDay]?.isOn(now) == true
  }

  /// The one safety check, so a page never asks what a message may not.
  private static func isLeftToAsk(_ now: Snapshot) -> Bool {
    let words = TellUsWords()
    let message = Message(
      id: PageID.askAbout.rawValue, rank: .question, title: words.stillLocking,
      shows: DateInterval(start: now.now, duration: 60), topics: [.question])
    return SafetyCheck().check(message, for: now.situation, at: now.now) != nil
  }

  /// Between their lock and unlock times, whether or not anything locked.
  private static func isNight(_ now: Snapshot) -> Bool {
    if now.lock.isNight { return true }
    guard let usual = now.usual else {
      let hour = now.clock(now.now).hour
      return hour >= Numbers.nightFrom || hour < Numbers.nightUntil
    }
    return [now.night, now.night.adding(-1, in: now.calendar)].contains { night in
      guard let hours = usual.byWeekday[night.weekday(in: now.calendar)] else { return false }
      return night.span(lock: hours.lock, unlock: hours.unlock, in: now.calendar)?
        .contains(now.now) == true
    }
  }
}

enum Numbers {
  /// Minutes.
  static let shortNight = 300
  /// Only for someone whose times nobody knows yet.
  static let nightFrom = 22
  static let nightUntil = 6
  /// An email link holds no more than a few pages.
  static let longestText = 2000
}

extension Snapshot {
  func clock(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }
}
