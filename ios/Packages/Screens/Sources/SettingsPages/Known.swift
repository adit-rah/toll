import Foundation
import Promises
import QuestionPages
import Words

/// Everything the app knows about someone, a row each. A fact no row shows fails a test.
enum KnownRow: Hashable, Sendable {
  case leaves, coffee, naps, weekends, bigDay, health
  /// Another answer they gave the plan.
  case answer(PlanQuestion)
  case asleep, awake, asleepFree, awakeFree, slept, lastNight, fellAsleep, mornings, nights
  case lateNights, tomorrow, outside, test, sky

  /// What they said comes before what was measured.
  static let all: [KnownRow] =
    [.leaves, .coffee, .naps, .weekends, .bigDay, .health]
    + PlanQuestion.allCases.filter { ![.coffee, .health, .test, .reviewed].contains($0) }
    .map(answer)
    + [
      .asleep, .awake, .asleepFree, .awakeFree, .slept, .lastNight, .fellAsleep, .mornings,
      .nights, .lateNights, .tomorrow, .outside, .test, .sky,
    ]

  /// The facts it shows, by name.
  var facts: [String] {
    switch self {
    case .leaves: [FactKey.leavesHome.id, FactKey.leavingChanges.id]
    case .coffee: [FactKey.drinksCoffeeLate.id]
    case .naps: [FactKey.naps.id]
    case .weekends: [FactKey.weekendsAreTheirs.id]
    case .bigDay: [FactKey.bigDay.id]
    case .answer(.healthSigns): [FactKey.fallsAsleepInDay.id]
    case .answer(.wantsMore): [FactKey.wantsMoreSleep.id]
    case .answer(.outside): [FactKey.opensCurtains.id]
    case .answer(.unlockedOften): [FactKey.leaveOpen.id]
    case .asleep: [FactKey.asleep.id, FactKey.sleepSettled.id]
    case .awake: [FactKey.awake.id]
    case .asleepFree: [FactKey.asleepWeekend.id, FactKey.weekendLaterMinutes.id]
    case .awakeFree: [FactKey.awakeWeekend.id]
    case .slept: [FactKey.weeknightSleepMinutes.id]
    case .lastNight: [FactKey.lastNightMinutes.id, FactKey.lastNight.id]
    case .fellAsleep: [FactKey.recentSleepStarts.id]
    case .mornings: [FactKey.recentWakeUps.id]
    case .nights: [FactKey.nightsKnown.id, FactKey.nightsRanLater.id, FactKey.sleepTracked.id]
    case .lateNights: [FactKey.fewerNights.id]
    case .tomorrow: [FactKey.firstStartTomorrow.id]
    case .outside: [FactKey.beenOutside.id]
    case .test: [FactKey.testRunning.id]
    case .health: [FactKey.healthAnswer.id]
    case .answer, .sky: []
    }
  }

  var id: String {
    if case .answer(let question) = self { return "answer-\(question.rawValue)" }
    return "\(self)"
  }

  /// Worked out from their nights, so they go together and are learned together.
  var isFromNights: Bool {
    switch self {
    case .asleep, .awake, .asleepFree, .awakeFree, .slept, .fellAsleep, .mornings, .nights,
      .lateNights:
      true
    default: false
    }
  }
}

/// The names the parts that make these facts have for them.
extension FactKey where Value == TimeOfDay {
  static var leavesHome: Self { .init("leaves.weekday") }
  static var firstStartTomorrow: Self { .init("tomorrow.firstStart") }
}
extension FactKey where Value == Bool {
  static var leavingChanges: Self { .init("leaves.changes") }
  static var drinksCoffeeLate: Self { .init("coffee.late") }
  static var naps: Self { .init("naps") }
  static var weekendsAreTheirs: Self { .init("weekends.theirs") }
  static var beenOutside: Self { .init("outside.today") }
  static var testRunning: Self { .init("test.running") }
  static var opensCurtains: Self { .init("plan.opensCurtains") }
  static var sleepSettled: Self { .init("asleep.settled") }
}
extension FactKey where Value == Int {
  static var nightsRanLater: Self { .init("recent.ranLater") }
  static var weekendLaterMinutes: Self { .init("weekend.later") }
  static var nightsKnown: Self { .init("nights.known") }
  static var weeknightSleepMinutes: Self { .init("sleep.weeknight.minutes") }
}
extension FactKey where Value == Night {
  static var bigDay: Self { .init("big.day") }
}

extension Snapshot {
  func known<V>(_ key: FactKey<V>) -> V? { facts.value(key, at: now) }

  /// The days a calendar numbers so, 1 for Sunday.
  func weekdays(_ numbers: [Int]) -> Phrase {
    let week = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: now) }
    return numbers.sorted().compactMap { number in
      week.first { calendar.component(.weekday, from: $0) == number }
        .map { Format.weekday($0, in: calendar) }
    }.joined(separator: ", ").phrase
  }

  /// An answer that's left only in the plan.
  func planHolds(_ question: PlanQuestion) -> [String]? {
    switch question {
    case .wantsMore: known(.wantsMoreSleep).map { [$0 ? "yes" : "no"] }
    case .outside: known(.opensCurtains) == true ? ["no"] : nil
    default: nil
    }
  }

  func answers(_ question: PlanQuestion) -> [String]? {
    own[.told]?[question.rawValue].flatMap { $0.isEmpty ? nil : $0 }
  }
}

extension PlanQuestion {
  /// Asked at one time about one thing. The plan has no way to take the answer back, so only what's
  /// kept of it here goes.
  var isAskedOnce: Bool {
    switch self {
    case .sooner, .helping, .keptEightWeeks, .asFarAsItGoes, .notWorking, .unlockedOften, .start,
      .times, .awakeLonger:
      true
    default: false
    }
  }

  /// What `SettingsCommand.forget` calls the answer.
  var toldName: String { "told.\(rawValue)" }
}

/// What a row says, and how it's put right.
struct KnownThing: Equatable {
  let row: KnownRow
  let name: Phrase
  let detail: Phrase
  /// Nil at night for a clock time.
  let value: Phrase?
  let fix: Fix

  enum Fix: Equatable {
    case page(PageID)
    case time(TimeOfDay)
    case yesOrNo(Bool)
    case coffee(String?)
    case sky
    /// Nothing they could know better, such as last night.
    case none
  }
}

extension KnownRow {
  func thing(_ now: Snapshot) -> KnownThing? {
    let words = KnownWords()
    func time(_ time: TimeOfDay) -> Phrase? { now.sayable(time) ? Format.time(time).phrase : nil }
    func thing(_ name: Phrase, _ detail: Phrase, _ value: Phrase?, _ fix: KnownThing.Fix)
      -> KnownThing
    { KnownThing(row: self, name: name, detail: detail, value: value, fix: fix) }
    func from(_ key: FactKey<TimeOfDay>) -> Phrase { words.source(now.facts[key]) }
    let told = SharedWords().youToldTheApp
    /// How many nights, and the first and last of their times.
    func between(_ times: [TimeOfDay]?, by order: (TimeOfDay) -> Int) -> (Phrase, Phrase?)? {
      guard let sorted = times?.sorted(by: { order($0) < order($1) }), let first = sorted.first,
        let last = sorted.last
      else { return nil }
      let sayable = now.sayable(first) && now.sayable(last)
      let said = first == last ? Format.time(first) : Format.range(first, last)
      return (words.from(nights: sorted.count), sayable ? said.phrase : nil)
    }

    switch self {
    case .leaves:
      if now.known(.leavingChanges) == true {
        return thing(words.leaves, told, words.itChanges, .none)
      }
      return now.known(.leavesHome).map { thing(words.leaves, told, time($0), .time($0)) }
    case .coffee:
      let answer = now.answers(.coffee)?.first
      guard let late = now.known(.drinksCoffeeLate) ?? answer.map({ $0 == "moreAfterLunch" })
      else { return nil }
      let by = late ? now.plan?.line(.lastCoffee)?.time : nil
      let small = answer == KnownWords.Coffee.smallAfterLunch.rawValue
      let value =
        small ? words.coffee(.smallAfterLunch) : by.flatMap(time).map { words.before($0.text) }
      return thing(
        words.coffee, told, value ?? (late ? words.afterLunch : words.notAfterLunch),
        .coffee(answer ?? (late ? "moreAfterLunch" : nil)))
    case .naps:
      return now.known(.naps).map { thing(words.naps, told, words.yes($0), .yesOrNo($0)) }
    case .weekends:
      return now.known(.weekendsAreTheirs).map {
        thing(words.weekends, told, words.yes($0), .yesOrNo($0))
      }
    case .bigDay:
      guard let night = now.known(.bigDay) else { return nil }
      let day = night.noon(in: now.calendar).map { Format.monthDay($0, in: now.calendar).phrase }
      return thing(words.bigDay, told, day, .page(.somethingBig))
    case .health:
      // A plan that can't be read is careful whatever was answered.
      let stands =
        (now.planState == .unreadable ? nil : now.known(.healthAnswer)) ?? .notAsked
      guard
        stands != .notAsked || now.situation.contains(.healthCaution) || now.answers(.health) != nil
      else { return nil }
      return thing(words.healthCheck, told, words.answered, .page(.healthCheck))
    case .answer(.healthSigns):
      // The plan keeps one of the signs, which may be all that's left of the answer.
      let ticked = now.known(.fallsAsleepInDay) == true ? [HealthSign.sleepyByDay.rawValue] : nil
      return (now.answers(.healthSigns) ?? ticked).map {
        thing(words.healthSigns, told, words.answer(.healthSigns, $0, time: time), .none)
      }
    case .answer(.unlockedOften) where now.known(.leaveOpen) != nil:
      return now.known(.leaveOpen).map {
        thing(words.name(of: .unlockedOften), words.fromNights, words.times($0.times), .none)
      }
    case .answer(let question):
      return (now.answers(question) ?? now.planHolds(question)).map { answers in
        thing(
          words.name(of: question), told, words.answer(question, answers, time: time),
          Self.fix(question, answers))
      }
    case .asleep:
      return now.known(.asleep).map {
        thing(words.asleep, from(.asleep), time($0), .page(.typeTimes))
      }
    case .awake:
      return now.known(.awake).map { thing(words.awake, from(.awake), time($0), .page(.typeTimes)) }
    case .asleepFree:
      guard let asleep = now.known(.asleepWeekend) else {
        return now.known(.weekendLaterMinutes).map {
          thing(words.freeDays, words.fromNights, words.later(minutes: $0), .page(.typeTimes))
        }
      }
      guard let later = now.known(.weekendLaterMinutes), later > 0, let at = time(asleep) else {
        return thing(words.freeDays, words.whenAsleep, time(asleep), .page(.typeTimes))
      }
      return thing(
        words.freeDays, words.asleepAt(at.text), words.later(minutes: later), .page(.typeTimes))
    case .awakeFree:
      return now.known(.awakeWeekend).map {
        thing(words.freeMornings, words.whenAwake, time($0), .page(.typeTimes))
      }
    case .slept:
      return now.known(.weeknightSleepMinutes).map {
        thing(words.slept, words.fromNights, Format.length(minutes: $0), .none)
      }
    case .lastNight:
      let minutes = now.known(.lastNightMinutes) ?? now.known(.lastNight)?.minutes
      return minutes.map {
        thing(words.lastNight, words.fromHealth, Format.length(minutes: $0), .none)
      }
    case .fellAsleep:
      // A night runs from noon to noon, so midnight comes after the evening.
      return between(now.known(.recentSleepStarts)?.map(\.time)) {
        ($0.minutes + 720) % 1440
      }.map { thing(words.fellAsleep, $0, $1, .none) }
    case .mornings:
      return between(now.known(.recentWakeUps)?.map(\.time)) { $0.minutes }
        .map { thing(words.gotUp, $0, $1, .none) }
    case .nights:
      let later = now.known(.nightsRanLater)
      guard let count = now.known(.nightsKnown) else {
        if let later { return thing(words.ranLater, words.fromNights, "\(later)".phrase, .none) }
        return now.known(.sleepTracked) == true
          ? thing(words.nightsCounted, words.fromHealth, nil, .none) : nil
      }
      return thing(
        words.nightsCounted, later.map(words.ranLater) ?? words.fromHealth, "\(count)".phrase,
        .none)
    case .lateNights:
      return now.known(.fewerNights).map {
        thing(words.ranLater, words.fromNights, now.weekdays($0.late), .none)
      }
    case .tomorrow:
      return now.known(.firstStartTomorrow).map {
        thing(words.tomorrow, words.fromCalendar, time($0), .none)
      }
    case .outside:
      return now.known(.beenOutside).map {
        thing(words.outside, told, words.yes($0), .yesOrNo($0))
      }
    case .test:
      // After a yes to the health question the plan has stopped it, and there's none to speak of.
      guard !now.situation.contains(.healthCaution) else { return nil }
      if now.known(.testRunning) == true {
        return thing(words.test, words.youStartedIt, words.running, .none)
      }
      return now.answers(.test) == nil ? nil : thing(words.test, told, words.answered, .none)
    case .sky:
      return thing(
        words.sky, now.sky.corrected ? told : words.fromTimeZone, now.sky.city.phrase, .sky)
    }
  }

  private static func fix(_ question: PlanQuestion, _ answers: [String]) -> KnownThing.Fix {
    switch question {
    case .keepsUp, .troubleHowOften: .page(.keepsUp)
    case .justTheLock: .page(.justTheLock)
    case .bedTime:
      answers.first.flatMap(Int.init).map { .time(TimeOfDay(minutes: $0)) } ?? .none
    case .under18, .outside, .lieAwake, .sleepsInDay, .easyStart, .wantsMore, .enough:
      ["yes", "no"].contains(answers.first) ? .yesOrNo(answers.first == "yes") : .none
    default: .none
    }
  }
}
