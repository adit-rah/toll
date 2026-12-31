import Promises
import Words

/// The sentences about health are here, each once and exactly as it was given.
struct LearnWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  let wakeAt = Phrase("Wake up at")
  let outsideBy = Phrase("Go outside by")
  let goOutside = Phrase("Go outside")
  let openTheCurtains = Phrase("Open the curtains")
  let whenLight = Phrase("when it’s light")
  let coffeeBy = Phrase("Last coffee by")
  let dimAt = Phrase("Dim the lights at")
  let asleepAround = Phrase("Asleep around")
  let awakeAt = Phrase("If you’re awake at")

  func heading(_ stop: Stop.Kind) -> Phrase {
    switch stop {
    case .wake: Phrase("Your morning helps set your night.")
    case .goOutside: Phrase("Daylight tells your body it’s morning.")
    case .coffee: Phrase("A lot of coffee can last until bedtime.")
    case .dimLights: Phrase(Said.lowLight)
    case .lock: Phrase("\(name) does this part for you.")
    case .asleep: Phrase("This is where extra sleep comes from.")
    case .awakeAtNight: Phrase("A bad night is OK.")
    }
  }

  /// Nil for the lock, which says its time.
  func about(_ stop: Stop.Kind) -> Phrase? {
    switch stop {
    case .wake:
      Phrase("Getting up at about the same time each day can make evenings easier.")
    case .goOutside:
      Phrase("\(Said.daylight) If it’s still dark, go when it’s light.")
    case .coffee:
      Phrase("\(Said.nineHours) \(Said.smallCup)")
    case .dimLights:
      Phrase("One small lamp is plenty. \(Said.brightLight)")
    case .lock: nil
    case .asleep:
      Phrase(
        "Mornings are hard to move. \(Said.earlierNight) Go to bed when you feel sleepy, not before."
      )
    case .awakeAtNight:
      Phrase(
        "\(Said.getUp) Then get up at your usual time. \(Said.nightsPass)")
    }
  }

  func canWakeYou(at time: String) -> Phrase { Phrase("\(name) can wake you at \(time).") }
  let widgetReminds = Phrase("Your Home Screen will remind you.")
  var countsBack: Phrase { Phrase("\(name) counts back from your own night.") }
  var getsDarker: Phrase { Phrase("\(name)’s own screens get darker too.") }
  func losesTrack(_ time: String) -> Phrase {
    Phrase("You said you lose track of time on your phone. At \(time) it’s taken care of.")
  }
  func lockIs(_ time: String) -> Phrase { Phrase("At \(time) it’s taken care of.") }
  func locks(_ apps: Int) -> Phrase {
    let calls = "Phone calls always work."
    return Phrase(apps == 0 ? calls : "\(SharedWords().appsLock(apps).text). \(calls)")
  }
  var movesSlowly: Phrase {
    Phrase("When you’re ready, \(name) moves things 15\u{a0}minutes at a time.")
  }
  var keepsPlan: Phrase { Phrase("\(name) keeps your usual plan for tomorrow.") }

  let seeMyPlan = Phrase("See my plan")
  let skipToMyPlan = Phrase("Skip to my plan")
  func progress(_ stop: Int, of all: Int) -> Phrase { Phrase("\(stop) of \(all)") }
  let needsTimes = Phrase("It goes through a day at your own times. Add them to begin.")
  let stillReading = Phrase("Your plan is still being read.")
  var cannotRead: Phrase {
    Phrase("Your plan can’t be read just now. \(name) tries again each time you open it.")
  }
  let nothingLocks = Phrase("It goes through your day once your apps are set to lock.")
  let enterTimes = Phrase("Enter my times")
  let inTheMorning = Phrase("It goes through your day, so it’s here when your apps unlock.")

  var lines: [Line] {
    let time = "12:05\u{a0}am"
    let stops = Stop.Kind.allCases
    return stops.map { Line(heading($0), .headline) }
      + stops.compactMap(about).map { Line($0, .text) }
      + [
        canWakeYou(at: time), widgetReminds, countsBack, getsDarker, losesTrack(time),
        lockIs(time), locks(0), locks(1), locks(6), movesSlowly, keepsPlan, needsTimes,
        inTheMorning, stillReading, cannotRead, nothingLocks,
      ].map { Line($0, .text) }
      + [seeMyPlan, skipToMyPlan, enterTimes].map { Line($0, .button) }
      + [
        wakeAt, outsideBy, goOutside, openTheCurtains, whenLight, coffeeBy, dimAt, asleepAround,
        awakeAt,
        progress(1, of: 7),
      ].map { Line($0, .label) }
  }
}

struct HelpWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  var notATreatment: Phrase {
    Phrase("\(name) isn’t a treatment for insomnia or any other sleep disorder.")
  }
  let talkToADoctor = Phrase(
    "If trouble sleeping keeps coming back, talk to a doctor.\n\(Said.askAboutCBT)")
  let getUp = Phrase(
    "If you’re lying awake, get up for a while. Go back to bed when you’re sleepy.")
  let whatToDo = Phrase("What to do when I can’t sleep")
  let chooseVoice = Phrase("Choose what the voice names")
  let justTheLock = Phrase("Use just the lock")
  let notes = Phrase("Notes for your appointment")

  var lines: [Line] {
    [notATreatment, talkToADoctor, getUp].map { Line($0, .text) }
      + [whatToDo, chooseVoice, justTheLock, notes].map { Line($0, .label) }
  }
}
