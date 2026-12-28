import Foundation
import Promises
import Trials
import Words

/// What the tests say. An answer is said plainly, and only by the test that found it.
struct TrialWords: WordBook {
  let name: AppName
  var shared: SharedWords { SharedWords(name: name) }

  // Starting one.
  var tryOne: Phrase { "Try one change.".phrase }
  var howItGoes: Phrase {
    "You pick a habit to change. \(name) mixes days with it and ordinary days, until the answer is clear."
      .phrase
  }
  var chooseAHabit: Phrase { "Choose a habit".phrase }
  var whatKeepsYouUp: Phrase { "What do you think keeps you up most?".phrase }
  var chooseToTest: Phrase { "Choose a habit to test.".phrase }
  var somethingElse: Phrase { "Something else".phrase }
  var dontKnow: Phrase { "I don’t know".phrase }
  var startTheTest: Phrase { "Start the test".phrase }

  /// As an answer to what keeps them up, or what they'd like to try.
  func asked(_ change: Change) -> Phrase {
    switch change.habit {
    case .lateCoffee: "Coffee after \(time(change))".phrase
    case .brightLights: "Bright lights after \(time(change))".phrase
    case .phoneInBed: "Using my phone in bed".phrase
    case .reading: "Reading before bed".phrase
    case .lateExercise: "Exercise after \(time(change))".phrase
    case .alcohol: "Alcohol in the evening".phrase
    case .coolRoom: "A cooler bedroom".phrase
    }
  }

  private func short(_ change: Change?) -> String? {
    switch change?.habit {
    case .lateCoffee: "coffee"
    case .brightLights: "lights"
    case .phoneInBed: "phone"
    case .reading: "reading"
    case .lateExercise: "exercise"
    case .alcohol: "alcohol"
    case .coolRoom: "cooler bedroom"
    case nil: nil
    }
  }

  /// "coffee and lights".
  private func both(_ pair: Pair) -> String {
    [short(pair.first), short(pair.second)].compactMap { $0 }.joined(separator: " and ")
  }

  func yourTest(_ pair: Pair) -> Phrase { "Your test: \(both(pair))".phrase }
  func title(_ pair: Pair) -> Phrase {
    let both = both(pair)
    return (both.prefix(1).uppercased() + both.dropFirst()).phrase
  }

  func someOfEach(_ change: Change) -> Phrase {
    "Some days \(with(change)), and some ordinary days. \(name) mixes the order. The first look is after \(Numbers.firstLook)\u{a0}days."
      .phrase
  }

  private func with(_ change: Change) -> String {
    switch change.habit {
    case .lateCoffee: "without coffee after \(time(change))"
    case .brightLights: "with dim lights from \(time(change))"
    case .phoneInBed: "without your phone in bed"
    case .reading: "with reading before bed"
    case .lateExercise: "without exercise after \(time(change))"
    case .alcohol: "without alcohol in the evening"
    case .coolRoom: "with a cooler bedroom"
    }
  }

  // While it's on.
  func resultsOn(_ day: String) -> Phrase { "Results on \(day)".phrase }
  var staysHidden: Phrase {
    "They stay hidden until then, so they don’t change what you do.".phrase
  }
  var keepGoing: Phrase { "Keep going".phrase }
  var endTheTest: Phrase { "End the test".phrase }
  func today(_ change: Change) -> Phrase {
    switch change.habit {
    case .lateCoffee: "No coffee after \(time(change)) today.".phrase
    case .brightLights: "Dim your lights at \(time(change)).".phrase
    case .phoneInBed: "No phone in bed tonight.".phrase
    case .reading: "Read before bed tonight.".phrase
    case .lateExercise: "No exercise after \(time(change)) today.".phrase
    case .alcohol: "No alcohol this evening.".phrase
    case .coolRoom: "Keep your bedroom cooler tonight.".phrase
    }
  }
  var ordinaryDay: Phrase { "Today is an ordinary day.".phrase }
  func dayOf(_ day: Int, _ all: Int, _ pair: Pair) -> Phrase {
    "Day \(day) of \(all) in your \(both(pair)) test.".phrase
  }
  func dayOf(_ day: Int, _ all: Int, results: String) -> Phrase {
    "Day \(day) of \(all). Results on \(results)".phrase
  }
  var leaveTodayOut: Phrase { "Leave today out of the test".phrase }

  // While one runs until it's clear.
  func nextLook(on day: String) -> Phrase { "Next look on \(day)".phrase }
  func nextLook(in days: Int) -> Phrase {
    days == 0 ? "Next look today.".phrase : "Next look in \(Format.count(days, "day")).".phrase
  }
  var notClearYet: Phrase { "Not clear yet.".phrase }
  func stillNotClear(in days: Int) -> Phrase {
    "\(notClearYet.text) \(nextLook(in: days).text)".phrase
  }
  var hiddenUntilClear: Phrase {
    "The answer stays hidden until it’s clear, so it doesn’t change what you do.".phrase
  }
  var paused: Phrase { "Your test is paused.".phrase }
  var pausedRow: Phrase { "Paused".phrase }
  var notCounted: Phrase { "These days aren’t counted.".phrase }
  func dayOf(_ day: Int, _ pair: Pair, looking days: Int) -> Phrase {
    "Day \(day) of your \(both(pair)) test. \(nextLook(in: days).text)".phrase
  }

  // The answer.
  func hasAnswer(_ pair: Pair) -> Phrase { "Your \(both(pair)) test has an answer.".phrase }
  func over(_ pair: Pair) -> Phrase { "Your \(both(pair)) test is over.".phrase }
  var seeTheAnswer: Phrase { "See the answer".phrase }
  var seeItLater: Phrase { "See it later".phrase }

  /// The headline, and what goes under it.
  func answer(_ verdict: Verdict, _ change: Change?) -> (title: Phrase, lead: Phrase?) {
    // Said as "about", so to the nearest 5.
    let minutes = Format.count(max(5, (verdict.minutes + 2) / 5 * 5), "minute")
    return switch verdict.kind {
    case .helped:
      (
        "\(changing(change)) helped.".phrase,
        "You fell asleep about \(minutes) earlier.".phrase
      )
    case .later:
      (
        "\(changing(change)) didn’t help.".phrase,
        "You fell asleep about \(minutes) later.".phrase
      )
    case .noBigDifference: (noBigDifference(change), nil)
    case .noClearAnswer:
      (
        verdict.days < Numbers.clearDays
          ? "No clear answer.".phrase
          : "\(Numbers.clearDays)\u{a0}days, and no clear answer.".phrase,
        "We’d leave this one.".phrase
      )
    }
  }

  private func changing(_ change: Change?) -> String {
    switch change?.habit {
    case .lateCoffee: "Skipping late coffee"
    case .brightLights: "Dim lights"
    case .phoneInBed: "No phone in bed"
    case .reading: "Reading before bed"
    case .lateExercise: "Skipping late exercise"
    case .alcohol: "Skipping alcohol"
    case .coolRoom: "A cooler bedroom"
    case nil: "The change"
    }
  }

  /// Short enough for a headline, whatever the habit.
  private func noBigDifference(_ change: Change?) -> Phrase {
    switch change?.habit {
    case .lateCoffee: "Late coffee makes no big difference for you.".phrase
    case .brightLights: "Bright lights: no big difference for you.".phrase
    case .phoneInBed: "Your phone makes no big difference for you.".phrase
    case .reading: "Reading makes no big difference for you.".phrase
    case .lateExercise: "Exercise makes no big difference for you.".phrase
    case .alcohol: "Alcohol makes no big difference for you.".phrase
    case .coolRoom: "A cooler room makes no big difference.".phrase
    case nil: "The change makes no big difference for you.".phrase
    }
  }

  // Ended early.
  var youEnded: Phrase { "You ended the test.".phrase }
  func saved(_ nights: Int) -> Phrase {
    "Your \(Format.nights(nights)) \(nights == 1 ? "is" : "are") saved.".phrase
  }
  var startAgain: Phrase { "Start it again".phrase }

  // The nights.
  func ready(_ nights: Int) -> Phrase { "Your \(Format.nights(nights)) are ready to see.".phrase }
  var seeYourNights: Phrase { "See your nights".phrase }
  var seeThemLater: Phrase { "See them later".phrase }
  func sideBySide(_ nights: Int) -> Phrase {
    "Your \(Format.nights(nights)), side by side".phrase
  }
  func noCause(_ nights: Int) -> Phrase {
    "Nights change a lot by themselves, so \(nights) can’t show a cause.".phrase
  }
  func series(_ change: Change?) -> Phrase {
    switch change?.habit {
    case .lateCoffee: "No coffee".phrase
    case .brightLights: "Dim lights".phrase
    case .phoneInBed: "No phone in bed".phrase
    case .reading: "Reading".phrase
    case .lateExercise: "No exercise".phrase
    case .alcohol: "No alcohol".phrase
    case .coolRoom: "Cooler bedroom".phrase
    case nil: "Ordinary days".phrase
    }
  }
  /// The chart, for someone who hears it.
  func heard(_ results: Results) -> Phrase {
    [results.first, results.second].map {
      "\(series($0.change).text): middle night \(Format.time($0.middle))."
    }.joined(separator: " ").phrase
  }
  var worthKeeping: Phrase { "Was either change worth keeping?".phrase }
  var worthKeepingOne: Phrase { "Was the change worth keeping?".phrase }
  var chooseWhatToKeep: Phrase { "Choose what to keep".phrase }

  // What they keep.
  var whatToKeep: Phrase { "What do you want to keep?".phrase }
  func rule(_ change: Change) -> Phrase {
    switch change.habit {
    case .lateCoffee: "No coffee after \(time(change))".phrase
    case .brightLights: "Dim lights at \(time(change))".phrase
    case .phoneInBed: "No phone in bed".phrase
    case .reading: "Reading before bed".phrase
    case .lateExercise: "No exercise after \(time(change))".phrase
    case .alcohol: "No alcohol in the evening".phrase
    case .coolRoom: "A cooler bedroom".phrase
    }
  }
  var shownOnHome: Phrase { "Shown on your Home Screen".phrase }
  var tryItAgain: Phrase { "Try it again".phrase }
  var neither: Phrase { "Neither".phrase }
  var nothing: Phrase { "Nothing".phrase }

  // All of them.
  var yourTests: Phrase { "Your tests".phrase }
  var finished: Phrase { "Finished".phrase }
  var keptThis: Phrase { "You kept this".phrase }
  var notForYou: Phrase { "Not for you".phrase }
  var startANew: Phrase { "Start a new test".phrase }

  // For someone tests are off for.
  var testsAreOff: Phrase { "Tests are off.".phrase }
  var changeAnswers: Phrase { "Change my answers".phrase }

  private func time(_ change: Change) -> String {
    change.time.map { Format.time($0, .short) } ?? ""
  }

  var lines: [Line] {
    let late = TimeOfDay(22, 50)
    let changes = Habit.allCases.map { habit in
      Change(habit, at: habit.time(lock: late).map { _ in late })
    }
    let pairs = changes.flatMap { one in changes.map { Pair(one, $0) } }
    let ones = changes.map { Pair($0, nil) }
    let day = "Wednesday, September\u{a0}23"
    let verdicts = [Verdict.Kind.helped, .later, .noBigDifference, .noClearAnswer].flatMap { kind in
      changes.flatMap { change in
        [20, Numbers.clearDays].map {
          answer(Verdict(kind, days: $0, minutes: 120), change)
        }
      }
    }
    let headlines =
      [
        tryOne, whatKeepsYouUp, chooseToTest, resultsOn(day), ordinaryDay, youEnded, ready(10),
        sideBySide(10), whatToKeep, yourTests, testsAreOff, nextLook(on: day), notClearYet, paused,
      ] + changes.map(today) + pairs.map(yourTest) + ones.map(hasAnswer) + ones.map(over)
      + verdicts.map(\.title)
    let texts =
      [
        howItGoes, staysHidden, saved(1), saved(6), noCause(10), worthKeeping, worthKeepingOne,
        hiddenUntilClear, notCounted, nextLook(in: 0), nextLook(in: 1), stillNotClear(in: 20),
      ] + changes.map(someOfEach) + pairs.map { dayOf(6, 10, $0) }
      + ones.map { dayOf(90, $0, looking: 20) } + verdicts.compactMap(\.lead)
    let buttons =
      [
        chooseAHabit, somethingElse, dontKnow, startTheTest, keepGoing, endTheTest, leaveTodayOut,
        startAgain, seeYourNights, seeThemLater, seeTheAnswer, seeItLater, chooseWhatToKeep,
        tryItAgain, neither, nothing, startANew, changeAnswers,
      ] + changes.map(asked) + changes.map(rule)
    let labels =
      [shownOnHome, finished, keptThis, notForYou, pausedRow, dayOf(6, 10, results: day)]
      + [series(nil)] + changes.map(series) + pairs.map(title)
    return headlines.map { Line($0, .headline) } + texts.map { Line($0, .text) }
      + buttons.map { Line($0, .button) } + labels.map { Line($0, .label) }
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
}
