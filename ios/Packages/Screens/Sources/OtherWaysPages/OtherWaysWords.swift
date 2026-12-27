import Promises
import Words

struct OtherWaysWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  let title = Phrase("Other ways to lock")
  let sayIt = Phrase("Say it to Siri")
  var phrase: Phrase { Phrase("“Lock my apps with \(name)”") }
  let control = Phrase("Control Center, or the Action button")
  let addLockNow = Phrase("Add “Lock now”")
  let watch = Phrase("Apple Watch")
  let addOnWatch = Phrase("Add the same button to Control Center there")
  let whenSleepTurnsOn = Phrase("When Sleep Focus turns on")
  let whenCharging = Phrase("When you plug in to charge")
  let threeSteps = Phrase("Three steps in Shortcuts")
  let sameApps = Phrase("All of them lock the same apps until the same\u{a0}time.")

  /// What Shortcuts calls things on an iPhone set to English.
  let sleepSteps = [
    Phrase("In Shortcuts, add an automation for Sleep."),
    Phrase("Choose When Turning On, then Run Immediately."),
    Phrase("Add Lock now."),
  ]
  let chargingSteps = [
    Phrase("In Shortcuts, add an automation for Charger."),
    Phrase("Choose Is Connected, then Run Immediately."),
    Phrase("Add Lock now."),
  ]

  var lines: [Line] {
    let labels = [title, sayIt, control, watch, whenSleepTurnsOn, whenCharging]
    let text = [phrase, addLockNow, addOnWatch, threeSteps, sameApps] + sleepSteps + chargingSteps
    return labels.map { Line($0, .label) } + text.map { Line($0, .text) }
  }
}
