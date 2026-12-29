import Foundation
import Promises
import Words

/// What the questions say. Pictures' words are letter for letter.
public struct QuestionWords: WordBook {
  public let name: AppName
  let shared: SharedWords

  public init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  public init() { self.init(name: .current) }

  var changesPlan: Phrase { "Your answer changes your plan.".phrase }
  var nothingToAsk: Phrase { "Nothing to ask right now".phrase }

  var moreOrSteadier: Phrase { "More sleep, or steadier sleep?".phrase }
  var moreSleep: Phrase { "More sleep".phrase }
  var steadierSleep: Phrase { "Steadier sleep".phrase }
  var coffee: Phrase { "Do you drink coffee or tea?".phrase }
  /// The plan's own ids for the answers.
  var coffeeAnswers: [(String, Phrase)] {
    [
      ("smallAfterLunch", "A small cup after lunch".phrase),
      ("moreAfterLunch", "More than that after lunch".phrase),
      ("morning", "Only in the morning".phrase), ("no", shared.no),
    ]
  }

  var wakes: Phrase { "What wakes you up?".phrase }
  var wakeAnswers: [(String, Phrase)] {
    [("alarm", "An alarm".phrase), ("other", "Something else".phrase)]
  }

  var outside: Phrase { "Can you get outside in the morning?".phrase }

  var leaveHome: Phrase { "When do you usually leave home?".phrase }
  var helpsCoffee: Phrase { "This helps \(name) time coffee and mornings.".phrase }
  var weekdays: Phrase { "Weekdays".phrase }
  var weekends: Phrase { "Weekends".phrase }
  var noUsualTime: Phrase { "No usual time".phrase }
  var differs: Phrase { "It’s different every day".phrase }

  var asFar: Phrase { "Your lock is 90\u{a0}minutes earlier now.".phrase }
  var stopsHere: Phrase {
    "\(name) stops here. If you can sleep in a little, a later wake-up time may help too.".phrase
  }
  var chooseWakeUp: Phrase { "Choose a wake-up time".phrase }
  var keepItAsItIs: Phrase { "Keep it as it is".phrase }

  var keptEightWeeks: Phrase { "You’ve kept your plan for 8\u{a0}weeks.".phrase }
  var isItHelping: Phrase { "Is it helping?".phrase }
  var monthly: Phrase { "Yes, check in once a month".phrase }
  var everySunday: Phrase { "Yes, keep every Sunday".phrase }
  var notReally: Phrase { "Not really".phrase }

  var leaveOpen: Phrase { "Leave this app open at night?".phrase }
  func unlockedFromIt(_ times: Int, weeks: Int) -> Phrase {
    "You unlocked your apps from it \(times)\u{a0}times in \(weeks)\u{a0}weeks.".phrase
  }
  var leaveIt: Phrase { "Leave it open".phrase }
  var keepLocked: Phrase { "Keep it locked".phrase }

  var fewerNights: Phrase { "Lock only on the nights you need it?".phrase }
  func ranLate(_ days: Phrase, weeks: Int) -> Phrase {
    "You’ve kept your plan for \(weeks)\u{a0}weeks. Before that, \(days.text) ran late.".phrase
  }
  var thoseNights: Phrase { "Only those nights".phrase }
  var everyNight: Phrase { "Keep every night".phrase }

  private static let weekdayNames = [
    "Sundays", "Mondays", "Tuesdays", "Wednesdays", "Thursdays", "Fridays", "Saturdays",
  ]

  /// "Sundays and Thursdays".
  func nights(_ weekdays: [Int]) -> Phrase {
    let names = weekdays.sorted().map { Self.weekdayNames[($0 + 6) % 7] }
    guard let last = names.last, names.count > 1 else { return (names.first ?? "").phrase }
    return "\(names.dropLast().joined(separator: ", ")) and \(last)".phrase
  }

  public var lines: [Line] {
    let headlines = [
      leaveOpen, fewerNights, coffee, wakes, outside, leaveHome, asFar, keptEightWeeks,
      nothingToAsk, moreOrSteadier,
    ]
    let buttons =
      coffeeAnswers.map(\.1) + wakeAnswers.map(\.1) + [
        leaveIt, keepLocked, thoseNights, everyNight, nights([1, 5]), differs, chooseWakeUp,
        keepItAsItIs, monthly, everySunday, notReally, noUsualTime, moreSleep, steadierSleep,
      ]
    let texts = [
      unlockedFromIt(4, weeks: 2), ranLate(nights([1, 5]), weeks: 8), changesPlan, helpsCoffee,
      stopsHere, isItHelping,
    ]
    return headlines.map { Line($0, .headline) } + buttons.map { Line($0, .button) }
      + texts.map { Line($0, .text) } + [weekdays, weekends].map { Line($0, .label) }
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
}
