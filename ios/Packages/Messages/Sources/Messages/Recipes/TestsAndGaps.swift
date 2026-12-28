import Foundation
import Promises

/// The one line for a day of a test, for its results, and for a free gap between two events.
/// None of them is ever a notification, none is there in the hour before the lock, and none at night.
extension Recipe {
  /// Before the plan's own lines, which say less about the same thing.
  static let testsAndGaps = [testToday, freeGap]

  static let testToday = Recipe(
    "test-today", [.line], rank: .plan, about: [.test, .reminder], off: .planLines,
    needs: [.appsUnlocked], opens: .testToday,
    shows: { context in
      guard let habit = context.fact(.testHabit) else { return nil }
      // Coffee is said in the morning, while there's still time. The rest is for the evening.
      let from = habit == "lateCoffee" ? Numbers.dayCardFromHour : Numbers.testEveningHour
      let until = context.hourBeforeLock
      return context.during(
        context.on(context.day, from),
        context.fact(.testAt).flatMap { at in until.map { min(at, $0) } } ?? until)
    },
    words: { context in
      guard let habit = context.fact(.testHabit), let day = context.fact(.testDay),
        let habits = context.fact(.testHabits),
        let title = context.words.test(habit, at: context.fact(.testAt).map(context.clock))
      else { return nil }
      return (title, context.words.dayOf(day, context.fact(.testDays), habits))
    })

  /// Its place is after everything the plan says, since it can wait and they can't.
  static let testReady = Recipe(
    "test-ready", [.line], rank: .plan, about: [.test], off: .planLines, needs: [.appsUnlocked],
    opens: .testReady,
    shows: { context in
      guard context.fact(.testReady) != nil else { return nil }
      if context.situation.contains(.veryShortNight) { return nil }
      // Nobody knows yet how last night went, so the morning is left alone.
      let known = context.fact(.lastNightMinutes) != nil
      guard let evening = context.on(context.day, Numbers.dayCardUntilHour),
        let lock = context.hourBeforeLock
      else { return nil }
      return context.during(
        context.on(context.day, known ? Numbers.dayCardFromHour : 12), min(evening, lock))
    },
    words: { context in
      context.fact(.testReady).map {
        context.fact(.testAnswered) == true
          ? (context.words.testHasAnswer, nil) : (context.words.nightsReady($0), nil)
      }
    },
    buttons: { context in
      let words = context.words
      let answered = context.fact(.testAnswered) == true
      return [.open(answered ? words.seeTheAnswer : words.seeYourNights, .testReady)]
    })

  static let freeGap = Recipe(
    "free-gap", [.line], rank: .freeTime, about: [.suggestion], off: .planLines,
    needs: [.appsUnlocked], opens: .freeGap,
    shows: { context in
      guard let gap = context.gap, let lock = context.hourBeforeLock else { return nil }
      return context.during(gap.offered.start, min(gap.offered.end, lock))
    },
    words: { context in
      context.gap.map {
        (context.words.noEventsUntil(context.clock($0.end)), context.words.awayFromPhone)
      }
    },
    buttons: { context in
      guard let start = context.fact(.gapStart), let notNow = context.fact(.gapNotNow) else {
        return []
      }
      // Only the page can ask iPhone to let the timer ring.
      let first: Message.Button =
        context.snapshot.allowed[.alarms] == true
        ? .say(context.words.startTen, start) : .open(context.words.startTen, .freeGap)
      return [first, .say(context.words.notNow, notNow)]
    })
}

extension Context {
  /// Nothing about a test or a gap is said later than this. By the date, because in the morning the
  /// night is still the one just had.
  fileprivate var hourBeforeLock: Date? {
    let lock = lockSpan(of: day)?.lock ?? on(day, Numbers.nightFromHour)
    return lock?.addingTimeInterval(-Double(Numbers.lastHourMinutes) * 60)
  }

  /// The one it is now.
  fileprivate var gap: (offered: DateInterval, end: Date)? {
    guard let offered = fact(.gapsOffered), let ends = fact(.gapsEnd) else { return nil }
    return zip(offered, ends).first { $0.0.start <= now && now < $0.0.end }.map { ($0.0, $0.1) }
  }
}

// MARK: What they need to know

extension FactKey where Value == String {
  /// What today of a test asks for. Not there on an ordinary day, or one that's left out.
  public static var testHabit: Self { .init("test.habit") }
}

extension FactKey where Value == [String] {
  public static var testHabits: Self { .init("test.habits") }
}

extension FactKey where Value == Bool {
  /// What's ready to see is an answer, not only nights.
  public static var testAnswered: Self { .init("test.answered") }
  /// Whether it's time to offer one.
  public static var testOffered: Self { .init("test.offer") }
}

extension FactKey where Value == Int {
  public static var testDay: Self { .init("test.day") }
  public static var testDays: Self { .init("test.days") }
  /// How many nights there are to see.
  public static var testReady: Self { .init("test.ready") }
}

extension FactKey where Value == Date {
  public static var testAt: Self { .init("test.at") }
}

extension FactKey where Value == [DateInterval] {
  public static var gapsOffered: Self { .init("gaps.offered") }
}

extension FactKey where Value == [Date] {
  /// When each one's next event starts.
  public static var gapsEnd: Self { .init("gaps.end") }
}

extension FactKey where Value == AppCommand {
  public static var gapStart: Self { .init("gaps.start") }
  public static var gapNotNow: Self { .init("gaps.not-now") }
}

// MARK: What they say

extension Words {
  /// Nil for a habit this version doesn't know, or one whose time is missing.
  func test(_ habit: String, at time: String?) -> String? {
    switch habit {
    case "lateCoffee": time.map { "No coffee after \($0) today" }
    case "brightLights": time.map { "Dim your lights at \($0)" }
    case "phoneInBed": "No phone in bed tonight"
    case "reading": "Read before bed tonight"
    case "lateExercise": time.map { "No exercise after \($0) today" }
    case "alcohol": "No alcohol this evening"
    case "coolRoom": "Keep your bedroom cooler tonight"
    default: nil
    }
  }

  /// No number of days where the test runs until it's clear.
  func dayOf(_ day: Int, _ days: Int?, _ habits: [String]) -> String? {
    let names = habits.compactMap { Self.short[$0] }
    guard names.count == habits.count, !names.isEmpty else { return nil }
    let of = days.map { " of \($0) in" } ?? " of"
    return "Day \(day)\(of) your \(names.joined(separator: " and ")) test."
  }

  static let short = [
    "lateCoffee": "coffee", "brightLights": "lights", "phoneInBed": "phone",
    "reading": "reading", "lateExercise": "exercise", "alcohol": "alcohol",
    "coolRoom": "cooler bedroom",
  ]

  func nightsReady(_ nights: Int) -> String { "Your \(nights) nights are ready to see" }
  var seeYourNights: String { "See your nights" }
  var testHasAnswer: String { "Your test has an answer" }
  var seeTheAnswer: String { "See the answer" }
  func noEventsUntil(_ at: String) -> String { "No events until \(at)" }
  var awayFromPhone: String { "Take 10 minutes away from your phone?" }
  var startTen: String { "Start 10 minutes" }
}
