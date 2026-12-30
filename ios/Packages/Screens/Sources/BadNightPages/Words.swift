import Alarm
import Promises
import SafetyCheck
import Words

/// Every sentence about health here is used exactly as it was given.
struct BadNightWords: WordBook {
  let shared: SharedWords

  let alarm: AlarmWords

  init(name: AppName) {
    shared = SharedWords(name: name)
    alarm = AlarmWords(name: name)
  }

  // How did you sleep?
  let howDidYouSleep = Phrase("How did you sleep last night?")
  let well = Phrase("Well")
  let badly = Phrase("Badly")
  let skip = Phrase("Skip")

  let howOftenSleepy = Phrase("How often are you sleepy in the day?")
  let rarely = Phrase("Rarely")
  let someDays = Phrase("Some days")
  let mostDays = Phrase("Most days")

  // A plan for today.
  let planForToday = Phrase("A plan for today")
  let canBeDangerous = Phrase(
    "Driving after a bad night can be dangerous. Coffee and naps don’t replace sleep.")
  let showTransit = Phrase("Show me transit in Maps")
  let openTheCurtains = Phrase("Open the curtains")
  let goOutside = Phrase("Go outside for \(Format.minutes(10))")
  let hardestTask = Phrase("Do your hardest task")
  let lastCoffee = Phrase("Have your last coffee")
  let napFor20 = Phrase("Nap for \(Format.minutes(20))")
  let onlyIfYouWant = Phrase("Only if you want to")
  let lockAsUsual = Phrase("Apps lock as usual")
  let whenSleepy = Phrase("Go to bed when you feel sleepy")
  let showOnHomeScreen = Phrase("Show this on my Home Screen")

  // The nap.
  let takeANap = Phrase("Take a 20\u{2011}minute nap?")
  let waitUntilAwake = Phrase("Wait until you’re fully awake before you\u{a0}drive.")
  func willRing(_ time: TimeOfDay) -> Phrase {
    Phrase("Your alarm will ring at \(Format.time(time)).")
  }
  func willRingAndWait(_ time: TimeOfDay) -> Phrase {
    Phrase("\(willRing(time).text) \(waitUntilAwake.text)")
  }
  func setYourOwnAndWait(_ time: TimeOfDay) -> Phrase {
    Phrase("\(alarm.setYourOwn(time).text) \(waitUntilAwake.text)")
  }
  let startAlarm = Phrase("Start the 20-minute alarm")
  let skipIt = Phrase("Skip it")
  let stopAlarm = Phrase("Stop the alarm")

  var lines: [Line] {
    let times = [TimeOfDay(13, 40), .init(0), .init(12)]
    let titles: [Phrase] =
      [howDidYouSleep, howOftenSleepy, planForToday, takeANap] + times.map(willRing)
    let texts =
      [SafetyCheck.drivingWarning, canBeDangerous, waitUntilAwake] + times.map(willRingAndWait)
      + times.map(setYourOwnAndWait)
    let labels = [
      rarely, someDays, mostDays, goOutside, openTheCurtains, hardestTask, lastCoffee, napFor20,
      onlyIfYouWant,
      lockAsUsual, whenSleepy,
    ]
    let buttons = [
      well, badly, skip, showTransit, showOnHomeScreen, startAlarm, skipIt, stopAlarm,
    ]
    return titles.map { Line($0, .headline) } + texts.map { Line($0, .text) }
      + labels.map { Line($0, .label) } + buttons.map { Line($0, .button) }
  }
}
