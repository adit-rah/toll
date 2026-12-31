import Foundation
import Promises
import Trials
import Words

/// What the 10-day tests say. None of it names a winner.
struct TrialWords: WordBook {
  let name: AppName
  var shared: SharedWords { SharedWords(name: name) }

  // Starting one.
  var tryTwo: Phrase { "Try two changes for 10\u{a0}days.".phrase }
  var howItGoes: Phrase {
    "You pick one habit to change and \(name) picks another. Then you see your nights side by side."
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

  func fiveOfEach(_ pair: Pair) -> Phrase {
    let days = Format.count(Numbers.daysOfEach, "day")
    let ordinary = "\(Numbers.daysOfEach)\u{a0}ordinary days"
    let second = pair.second.map { "\(days) \(with($0))" } ?? ordinary
    return "\(days) \(with(pair.first)), and \(second). \(name) mixes the order.".phrase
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
  func resultsTitle(_ day: String) -> Phrase { "Results on \(day).".phrase }
  var staysHidden: Phrase {
    "They stay hidden until then, so they don’t change what you do.".phrase
  }
  var keepGoing: Phrase { "Keep going".phrase }
  var endTheTest: Phrase { "End the test".phrase }
  var endTheTestAsked: Phrase { "End the test?".phrase }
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
  var shownOnHome: Phrase { "Shown on Tonight".phrase }
  var tryBoth: Phrase { "Try both for 10 more days".phrase }
  var tryItAgain: Phrase { "Try it for 10 more days".phrase }
  var neither: Phrase { "Neither".phrase }
  var nothing: Phrase { "Nothing".phrase }

  // All of them.
  var yourTests: Phrase { "Your tests".phrase }
  var changesAndTests: Phrase { "Changes and tests".phrase }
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
    let day = "Wednesday, September\u{a0}23"
    let headlines =
      [
        tryTwo, whatKeepsYouUp, chooseToTest, resultsOn(day), resultsTitle(day), ordinaryDay,
        youEnded, ready(10),
        sideBySide(10), whatToKeep, yourTests, changesAndTests, testsAreOff,
      ] + changes.map(today) + pairs.map(yourTest)
    let texts =
      [howItGoes, staysHidden, saved(1), saved(6), noCause(10), worthKeeping, worthKeepingOne]
      + pairs.map(fiveOfEach) + pairs.map { dayOf(6, 10, $0) }
    let buttons =
      [
        chooseAHabit, somethingElse, dontKnow, startTheTest, keepGoing, endTheTest, endTheTestAsked,
        leaveTodayOut,
        startAgain, seeYourNights, seeThemLater, chooseWhatToKeep, tryBoth, tryItAgain, neither,
        nothing, startANew, changeAnswers,
      ] + changes.map(asked) + changes.map(rule)
    let labels =
      [shownOnHome, finished, keptThis, notForYou, dayOf(6, 10, results: day), series(nil)]
      + changes.map(series) + pairs.map(title)
    return headlines.map { Line($0, .headline) } + texts.map { Line($0, .text) }
      + buttons.map { Line($0, .button) } + labels.map { Line($0, .label) }
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
}
