import Foundation
import Pages
import Promises
import Words

/// "Something isn't working", and "Do you fall asleep sooner now?".
enum OtherPages {
  static func notWorking(_ looking: Looking, _ words: SundayWords) -> Page {
    let now = looking.now
    var choices: [Choice] = []
    // Only where there's a night to move, and not while it's running.
    if now.plan != nil, !now.lock.isNight, !looking.quiet {
      choices.append(Choice("cant", words.cantSleep, detail: words.movesLater))
    }
    choices += [
      Choice("mornings", words.mornings, detail: words.anotherWakeUp),
      Choice("apps", words.appsLater, detail: words.changeTheLock),
      Choice("days", words.daysChanged, detail: words.newJob),
    ]
    if now.plan != nil, !now.situation.contains(.troubleSleeping), !looking.quiet {
      choices.append(Choice("awake", words.awakeALot, detail: words.leavesSleep))
    }
    return Page(
      .notWorking, .list, wayOut: .back, title: words.whatIsnt,
      parts: [.choices(id: "what", choices, chosen: [], many: false)])
  }

  static func unlocks(_ looking: Looking, _ words: SundayWords) -> Page {
    let now = looking.now
    guard now.facts.value(.planAsks, at: now.now)?.contains(.unlockedOften) == true else {
      return ReviewPages.nothing(.askUnlocks, words)
    }
    return Page(
      .askUnlocks, .list, wayOut: .close, title: words.fitBetter,
      parts: [ReviewPages.unlockAnswers(words)])
  }

  static func sooner(_ looking: Looking, _ words: SundayWords) -> Page {
    let now = looking.now
    guard !now.lock.isNight,
      now.facts.value(.planAsks, at: now.now)?.contains(.sooner) == true,
      let moved = now.facts.value(.lockMoved, at: now.now)
    else { return ReviewPages.nothing(.askSooner, words) }
    return Page(
      .askSooner, .above, wayOut: .close, title: words.sooner,
      lead: words.lockedEarlier(moved.minutes, weeks: moved.weeks),
      parts: [
        .choices(
          id: "sooner",
          [
            Choice("sooner", words.yesSooner), Choice("same", words.aboutTheSame),
            Choice("longer", words.lieLonger),
          ], chosen: [], many: false)
      ])
  }
}
