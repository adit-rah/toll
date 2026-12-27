import Foundation

/// One stretch of sleep as the phone read it, on the clock of the place it was slept in.
public struct SleepDay: Codable, Sendable, Equatable {
  public enum From: String, Codable, Sendable {
    /// Apple Health, from a watch, a ring or another tracker.
    case sleep
    /// When steps stopped and started. It can't say whether an earlier lock brought earlier sleep.
    case steps
  }

  public let asleep: Date
  public let wake: Date
  public let zone: String
  public let from: From

  public init(asleep: Date, wake: Date, zone: String, from: From = .sleep) {
    self.asleep = asleep
    self.wake = wake
    self.zone = zone
    self.from = from
  }
}

/// The plan's questions, by the id an answer comes back with. An answer always changes the plan.
public enum PlanQuestion: String, Codable, Sendable, CaseIterable {
  // Asked in setup.
  case keepsUp, troubleHowOften, justTheLock, health, healthSigns, under18, bedTime, lieAwake,
    sleepsInDay, start
  /// There's no usual time, so the times have to be typed.
  case times
  // One at a time, in the first two weeks.
  case coffee, wakes, outside
  // About how it's going.
  case sooner, unlockedOften, keptEightWeeks, asFarAsItGoes, helping, notWorking
  case easyStart, wantsMore, enough, test
  /// "Are you awake longer at night, or worrying more about sleep?", "yes" or "no", once a week. Two
  /// yeses with no "no" between stop earlier nights for good.
  case awakeLonger
  /// This Sunday's review was looked through. It takes no answer.
  case reviewed
  /// How their afternoons are after 4 weeks: "awake", "same" or "tired".
  case afternoons
  /// Their weekends start much later than their weeks. It takes no answer.
  case mornings
}

/// What an offer says, and its two buttons.
public struct OfferWords: Sendable, Equatable {
  public let title: Phrase
  public let detail: Phrase?
  public let accept: Phrase
  public let keep: Phrase

  public init(title: Phrase, detail: Phrase?, accept: Phrase, keep: Phrase) {
    self.title = title
    self.detail = detail
    self.accept = accept
    self.keep = keep
  }
}
