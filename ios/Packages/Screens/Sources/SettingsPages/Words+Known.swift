import Promises
import Words

struct KnownWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  var workedOut: Phrase { "What \(name) has worked out".phrase }
  let staysHere = Phrase("It stays on this iPhone. Tap one to correct it or delete it.")
  let noTimesAtNight = Phrase("It stays on this iPhone. Times show again when your apps unlock.")
  let deleteAll = Phrase("Delete all of it")
  let delete = Phrase("Delete")
  let deleteLater = Phrase("You can delete this when your apps unlock.")
  let undo = Phrase("Undo")
  let changeAnswer = Phrase("Change my answer")
  let changeDay = Phrase("Change the day")
  let openList = Phrase("Open the list")
  var remindersStay: Phrase {
    "Reminders is off for \(name), so reminders made for these stay there.".phrase
  }
  let gone = Phrase("Nothing here now")

  let leaves = Phrase("You leave home")
  let itChanges = Phrase("It changes")
  let coffee = Phrase("Coffee")
  func before(_ time: String) -> Phrase { "Before \(time)".phrase }
  let afterLunch = Phrase("After lunch")
  let notAfterLunch = Phrase("Not after lunch")
  let naps = Phrase("You nap")
  let weekends = Phrase("Leave weekends alone")
  let bigDay = Phrase("Your big day")
  let ramadan = Phrase("Ramadan")
  func from(day: String) -> Phrase { "From \(day)".phrase }
  let whichIsWork = Phrase("Which calendar is work?")
  func wellSpent(_ evenings: Int, of all: Int) -> Phrase {
    SharedWords(name: name).wellSpent(evenings, of: all)
  }
  let healthCheck = Phrase("Health check")
  let healthSigns = Phrase("Health signs")
  let answered = Phrase("Answered")
  let healthDeleted = Phrase("Without an answer, tests and earlier nights stay off.")

  let asleep = Phrase("You fall asleep")
  let awake = Phrase("You wake up")
  let freeDays = Phrase("On free days")
  let freeMornings = Phrase("On free mornings")
  let whenAsleep = Phrase("When you fall asleep")
  let whenAwake = Phrase("When you wake up")
  func asleepAt(_ time: String) -> Phrase { "Asleep at \(time)".phrase }
  func later(minutes: Int) -> Phrase {
    let length = Format.length(minutes: minutes)
    let short = minutes >= 60 && minutes % 60 == 0 ? "\(minutes / 60)\u{a0}h" : length.text
    return Phrase("\(short) later", spoken: "\(length.voice) later")
  }
  let slept = Phrase("You sleep on weeknights")
  let lastNight = Phrase("Last night")
  let fellAsleep = Phrase("When you fell asleep")
  let gotUp = Phrase("When you got up")
  let nightsCounted = Phrase("Nights counted")
  let ranLater = Phrase("Nights that ran later")
  func ranLater(_ nights: Int) -> Phrase { "\(Format.nights(nights)) ran later".phrase }
  func times(_ count: Int) -> Phrase { Format.count(count, "time").phrase }
  let twelveWeeks = Phrase("Your first 12 weeks")
  let illNights = Phrase("Nights you were ill")
  let tomorrow = Phrase("Tomorrow starts")
  let outside = Phrase("You went outside today")
  let test = Phrase("10-day test")
  let yourTests = Phrase("Your tests")
  let youStartedIt = Phrase("You started it")
  let running = Phrase("Running")
  let sky = Phrase("Your sky")

  let fromNights = Phrase("From your nights")
  let fromHealth = Phrase("From Apple Health")
  let fromSteps = Phrase("From when your steps stop and start")
  let fromCalendar = Phrase("From your calendar")
  let fromTimeZone = Phrase("From your time zone")
  let beforeItKnows = Phrase("Until it knows yours")
  let steady = Phrase("This moved less than 30\u{a0}minutes in the last week.")
  let goesTogether = Phrase(
    "Deleting this deletes everything worked out from your nights. It starts again tonight.")
  let useWhereIAm = Phrase("Use where I am")
  let onlyCityKept = Phrase("Only the nearest big city is kept.")
  let noPlace = Phrase("Where you are couldn’t be read. Your sky stays as it is.")
  let skyIsOnlyThePicture = Phrase("It changes the picture in your window, and never the lock.")

  func yes(_ yes: Bool) -> Phrase { yes ? SharedWords().yes : SharedWords().no }

  func source<V>(_ fact: Fact<V>?) -> Phrase {
    switch fact?.source {
    case .told, nil: SharedWords(name: name).youToldTheApp
    case .startingGuess: beforeItKnows
    case .measured(let nights):
      fact?.within.map { within(minutes: $0, nights: nights) } ?? from(nights: nights)
    }
  }
  func within(minutes: Int, nights: Int) -> Phrase {
    Phrase(
      "Within \(minutes)\u{a0}min, \(Format.nights(nights))",
      spoken: "Within \(Format.minutes(minutes)), \(Format.nights(nights))")
  }
  func from(nights: Int) -> Phrase { "From \(Format.nights(nights))".phrase }

  enum Coffee: String, CaseIterable { case smallAfterLunch, moreAfterLunch, morning, no }

  func coffee(_ answer: Coffee) -> Phrase {
    switch answer {
    case .smallAfterLunch: Phrase("A small cup after lunch")
    case .moreAfterLunch: Phrase("More than that after lunch")
    case .morning: Phrase("Only in the morning")
    case .no: Phrase("No")
    }
  }

  /// The answers they gave the plan, by what each is about.
  func name(of question: PlanQuestion) -> Phrase {
    switch question {
    case .keepsUp: Phrase("What keeps you up")
    case .troubleHowOften: Phrase("Trouble sleeping")
    case .justTheLock: Phrase("Just the lock")
    case .health: healthCheck
    case .healthSigns: healthSigns
    case .under18: Phrase("You’re under 18")
    case .bedTime: Phrase("You get into bed")
    case .lieAwake: Phrase("You lie awake")
    case .sleepsInDay: Phrase("You sleep in the day")
    case .start: Phrase("When you began")
    case .times: Phrase("Times you typed")
    case .coffee: coffee
    case .wakes: Phrase("What wakes you")
    case .outside: Phrase("You can get outside")
    case .sooner: Phrase("Falling asleep sooner")
    case .unlockedOften: Phrase("Unlocking at night")
    case .keptEightWeeks: Phrase("After 8 weeks")
    case .asFarAsItGoes: Phrase("The earliest lock")
    case .helping: Phrase("Whether it helps")
    case .notWorking: Phrase("What isn’t working")
    case .easyStart: Phrase("An easy start")
    case .wantsMore: Phrase("You want more sleep")
    case .enough: Phrase("You sleep enough")
    case .test: test
    case .awakeLonger: Phrase("Awake longer or worrying more")
    case .afternoons: Phrase("Your afternoons")
    case .reviewed, .mornings: answered
    }
  }

  func answer(_ question: PlanQuestion, _ answers: [String], time: (TimeOfDay) -> Phrase?)
    -> Phrase?
  {
    if question == .bedTime {
      return answers.first.flatMap(Int.init).flatMap { time(.init(minutes: $0)) }
    }
    if answers == ["yes"] || answers == ["no"] { return yes(answers == ["yes"]) }
    if question == .wakes, answers == ["alarm"] { return Phrase("An alarm") }
    return answers.count > 1 ? Format.count(answers.count, "answer").phrase : answered
  }

  var lines: [Line] {
    let time = "12:05\u{a0}am"
    let labels = [
      leaves, itChanges, coffee, before(time), afterLunch, notAfterLunch, naps, weekends, bigDay,
      healthCheck, answered, asleep, awake, freeDays, freeMornings, whenAsleep, whenAwake,
      fellAsleep, gotUp,
      asleepAt(time), later(minutes: 60), later(minutes: 75), later(minutes: 20), slept, lastNight,
      nightsCounted, ranLater, ranLater(1), times(5), twelveWeeks, illNights, tomorrow, outside,
      test, yourTests, youStartedIt, ramadan, from(day: "September\u{a0}30"), whichIsWork,
      wellSpent(0, of: 1), wellSpent(18, of: 21), running, sky,
      fromNights, fromHealth, fromSteps, fromCalendar, fromTimeZone, beforeItKnows,
      within(minutes: 35, nights: 22), from(nights: 1), Phrase("An alarm"), Phrase("2 answers"),
    ]
    return [workedOut, gone].map { Line($0, .headline) }
      + [
        staysHere, noTimesAtNight, deleteLater, healthDeleted, steady, goesTogether,
        skyIsOnlyThePicture, remindersStay, onlyCityKept, noPlace,
      ]
      .map { Line($0, .text) }
      + [deleteAll, delete, undo, changeAnswer, changeDay, openList, useWhereIAm]
      .map { Line($0, .button) }
      + Coffee.allCases.map { Line(coffee($0), .button) }
      + (labels + PlanQuestion.allCases.map(name)).map { Line($0, .label) }
  }
}
