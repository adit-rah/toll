import Promises
import Words

struct ChangeWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  // MARK: Pause
  var pauseQuestion: Phrase { "Pause \(name)?".phrase }
  var appsWontLock: String { "Your apps won’t lock while \(name) is paused." }
  func alarmStillRings(_ time: String?) -> String {
    time.map { "Your \($0) alarm still rings." } ?? "Your alarm still rings."
  }
  let tonightOnly = Phrase("Tonight only")
  /// "Study still locks today."
  func stillLocksToday(_ names: [String]) -> Phrase? {
    guard let first = names.first else { return nil }
    return (names.count == 1 ? "\(first) still locks today" : "Your daytime locks still lock today")
      .phrase
  }
  let oneWeek = Phrase("1 week")
  let untilTurnedOn = Phrase("Until I turn it back on")
  let nothingLocks = Phrase("Nothing locks yet")
  let setTimes = Phrase("Set the times")
  func stayLocked(_ unlock: String) -> String {
    "Your apps stay locked until \(unlock). The pause starts then."
  }
  func startsAt(_ unlock: String) -> String { "The pause starts at \(unlock)." }
  let startsAfter = Phrase("The pause starts when apps unlock.")
  func startsThen(until day: String?) -> Phrase {
    "It lasts until \(day ?? "you turn it back on").".phrase
  }
  let dontPause = Phrase("Don’t pause")
  var isPaused: Phrase { "\(name) is paused.".phrase }
  func pausedUntil(_ day: String?) -> Phrase {
    "Your apps won’t lock until \(day ?? "you turn it back on").".phrase
  }
  var turnBackOn: Phrase { "Turn \(name) back on".phrase }

  let turnOnAndLock = Phrase("Turn on and lock now")

  // MARK: Paused, no end date
  var offUntil: Phrase { "\(name) is off until".phrase }
  let youTurnItOn = Phrase("you turn it on")
  let wontLock = Phrase("Your apps won’t lock.")
  let whatDidntWork = Phrase("What didn’t work?")
  let theTime = Phrase("The time")
  let theApps = Phrase("The apps")
  let didntHelp = Phrase("It didn’t help")
  let locking = Phrase("Locking")
  let on = Phrase("On")
  let isPausedShort = Phrase("Paused")

  // MARK: Something's changed
  let whatChanged = Phrase("What changed?")
  var chooseOne: Phrase { "Choose one to see what \(name) will do.".phrase }
  let newBaby = Phrase("I have a new baby")
  let imIll = Phrase("I’m ill")
  let imAway = Phrase("I’m away")
  let hardTime = Phrase("I’m going through a hard time")
  let shifts = Phrase("I work shifts")
  let somethingBig = Phrase("Something big is coming up")
  let ramadan = Phrase("It’s Ramadan")
  func since(_ day: String) -> Phrase { "Since \(day)".phrase }

  // MARK: Ill
  let stillLock = Phrase("Should your apps still lock?")
  let stopUntilBetter = "Suggestions and tests stop until you’re better."
  let keepLocking = Phrase("Keep locking them")
  let pauseUntilBetter = Phrase("Pause until I’m better")
  func ill(since day: String?) -> Phrase { "You’re ill\(from(day)).".phrase }
  let appsStillLock = "Your apps still lock."
  let pauseStartsAfter = "The pause starts when apps unlock."
  let backToNormal = Phrase("Go back to normal")
  let normalAndLock = Phrase("Go back to normal and lock now")

  // MARK: Away
  let whenBack = Phrase("When are you back?")
  let stopUntilThen = "Suggestions and tests stop until then."
  let anotherDay = Phrase("Choose another day")
  let dontKnow = Phrase("I don’t know yet")
  func away(since day: String?) -> Phrase { "You’re away\(from(day)).".phrase }
  /// After a yes to the health question there are no tests to come back.
  func back(_ day: String, tests: Bool = true) -> String {
    "\(tests ? "Suggestions and tests" : "Suggestions") start again on \(day)."
  }
  let stopWhileAway = "Suggestions and tests stop while you’re away."
  let changeDay = Phrase("Change the day")
  let dayBack = Phrase("The day you’re back")
  let endsByItself = Phrase("Your plan goes back to normal that day.")
  let dayTomorrow = Phrase("You can choose the day in the morning.")

  private func from(_ day: String?) -> String { day.map { ", since \($0)" } ?? "" }

  var lines: [Line] {
    let time = "12:05\u{a0}am"
    let day = "Wednesday, September\u{a0}30"
    let alarm = alarmStillRings(time)
    let headlines = [
      pauseQuestion, nothingLocks, startsAfter, isPaused, whatChanged, stillLock, whenBack,
      ill(since: "September\u{a0}30"), ill(since: nil), away(since: "September\u{a0}30"),
      away(since: nil),
    ]
    let texts =
      [
        "\(appsWontLock) \(alarm)", "\(stayLocked(time)) \(alarm)", "\(startsAt(time)) \(alarm)",
        "\(stopUntilBetter) \(alarm)", "\(stopUntilBetter) \(alarmStillRings(nil))",
        "\(stopUntilBetter) \(appsStillLock)", "\(stopUntilBetter) \(wontLock.text)",
        "\(stopUntilBetter) \(pauseStartsAfter)", "\(stopUntilThen) \(appsStillLock)",
        "\(back(day)) \(pauseStartsAfter)", "\(stopWhileAway) \(wontLock.text)",
      ].map(\.phrase) + [
        startsThen(until: day), startsThen(until: nil), pausedUntil(day), pausedUntil(nil),
        wontLock, chooseOne, endsByItself, dayTomorrow, stopUntilBetter.phrase,
        stopUntilThen.phrase,
        stopWhileAway.phrase, back(day).phrase,
        back(day, tests: false).phrase,
      ]
    let buttons = [
      tonightOnly, oneWeek, untilTurnedOn, dontPause, turnBackOn, theTime, theApps, didntHelp,
      keepLocking, pauseUntilBetter, backToNormal, anotherDay, dontKnow, changeDay, day.phrase,
      setTimes, turnOnAndLock, normalAndLock,
    ]
    let labels =
      [
        offUntil, youTurnItOn, whatDidntWork, locking, on, isPausedShort, newBaby, imIll, imAway,
        hardTime, shifts, somethingBig, ramadan, since("September\u{a0}30"), dayBack,
      ] + [["Study"], ["Study", "Work"]].compactMap(stillLocksToday)
    return headlines.map { Line($0, .headline) } + texts.map { Line($0, .text) }
      + buttons.map { Line($0, .button) } + labels.map { Line($0, .label) }
  }
}
