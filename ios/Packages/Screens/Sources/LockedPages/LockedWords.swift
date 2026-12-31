import Promises
import Words

struct LockedWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  let whatDoYouNeed = Phrase("What do you need?")
  let unlocksNow = Phrase("Unlocks now")
  let fiveRightAway = Phrase("Unlocks for 5\u{a0}minutes, right away")
  let fiveMinutes = Phrase("I need 5\u{a0}minutes")
  func inOneMinute(_ left: (Int, of: Int)?) -> Phrase {
    let wait = "Unlocks in 1\u{a0}minute"
    guard let left else { return Phrase(wait) }
    let some = "\(left.0) of \(left.of) left this week"
    return Phrase(left.0 == 0 ? some : "\(wait). \(some)")
  }
  let imUp = Phrase("I’m up")
  let untilTonight = Phrase("Unlocks your apps until tonight")

  let thenFiveMinutes = Phrase("Then you have 5 minutes.", large: "Then 5 minutes.")
  let thenTheyLock = Phrase("Then they lock again.")
  let lockAgain = Phrase("Lock them again now")
  let unlocked = Phrase("Your apps are unlocked.")
  let mayNotLock = Phrase("They may not lock again by themselves.")
  let timeIsUp = Phrase("Your 5 minutes are up.")

  let noneLeft = Phrase("No 5\u{2011}minute unlocks left this week.")
  let stillWorks = Phrase("Still works. Unlocks now")
  let stillLocked = Phrase("Your apps are still locked.")
  let cantStart = Phrase("A 5\u{2011}minute unlock can’t start now. “It’s urgent” still works.")
  let cantStartNow = Phrase("A 5\u{2011}minute unlock can’t start now.")
  let urgentWorks = Phrase("“It’s urgent” still works.")

  let shouldBeUnlocked = Phrase("Your apps should be unlocked by now.")
  let isOneLocked = Phrase("Is an app still locked?")

  /// The number changes each second, so VoiceOver gets a sentence that stays true.
  func unlockIn(seconds: Int) -> Phrase {
    Phrase(
      "Your apps unlock in \(Format.count(max(1, seconds), "second")).",
      spoken: "Your apps unlock in less than 1 minute.")
  }
  func unlockedFor(minutes: Int) -> Phrase {
    let time = minutes == 60 ? Format.hours(1) : Format.minutes(max(1, minutes))
    return Phrase("Your apps are unlocked for \(time).")
  }
  func moreOnMonday(_ unlocks: Int) -> Phrase {
    Phrase("You get \(unlocks) more on Monday at noon.")
  }

  var lines: [Line] {
    let headlines = [
      whatDoYouNeed, unlockIn(seconds: 1), unlockIn(seconds: 60), unlockedFor(minutes: 1),
      unlockedFor(minutes: 5), unlockedFor(minutes: 60), unlocked, timeIsUp, noneLeft, stillLocked,
      cantStartNow, shouldBeUnlocked,
    ]
    let text = [
      thenFiveMinutes, thenTheyLock, mayNotLock, cantStart, urgentWorks, isOneLocked,
      moreOnMonday(1),
      moreOnMonday(5),
    ]
    let labels = [
      unlocksNow, fiveRightAway, inOneMinute(nil), inOneMinute((2, of: 3)),
      inOneMinute((0, of: 3)), untilTonight, stillWorks,
    ]
    return headlines.map { Line($0, .headline) } + text.map { Line($0, .text) }
      + [fiveMinutes, imUp, lockAgain].map { Line($0, .button) }
      + labels.map { Line($0, .label) }
  }
}
