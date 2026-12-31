import Foundation
import Promises
import Words

/// Every sentence, in every form it takes, so a test can read them all.
extension PlanPageWords {
  public var lines: [Line] {
    headlines.map { Line($0, .headline) } + buttons.map { Line($0, .button) }
      + texts.map { Line($0, .text) } + labels.map { Line($0, .label) }
  }

  private var headlines: [Phrase] {
    [why("12:05\u{a0}am"), soFar, goOutsideOnceLight]
  }

  private var buttons: [Phrase] {
    [add, addIt, somethingIsntWorking, whereFrom, change, takeOut, undo]
  }

  private var texts: [Phrase] {
    let at = "12:05\u{a0}am"
    return PlanLineKind.allCases.compactMap(health)
      + PlanLineKind.allCases.map { next($0, at) }
      + [
        noPlanYet, chooseBeforeTheLock, nothingChanged, hereInTheDay,
        howSure, fair, generalRule, whereTodayWent,
        changes(1, since: "September"), changes(12, since: "September"),
        fridayAndSaturday(at), setYourOwnAlarm(at), setYourOwnAlarmInstead(at), keep(at),
        on("September 30", youSaidKeep),
      ]
  }

  private var labels: [Phrase] {
    let at = "12:05\u{a0}am"
    let outs: [LeftOut.Why] = [
      .theyRemovedIt, .notAsked, .answerRuledItOut, .situation, .shortOfSleep, .justTheLock,
    ]
    let locks: [LockState] = [
      .broken(.accessOff), .broken(.filesUnusable), .notSetUp(.apps), .notSetUp(.times),
      .paused(.chosen, until: nil), .away, .skipped, .overdue(since: .distantPast), .open,
    ]
    return outs.map(why)
      + locks.map { lockDetail(LockStatus($0, span: nil, apps: 6, unlocksLeft: 3, version: 0)) }
      + [
        notInYourPlan, nightLock, appsUnlock, alarm, alarmOn, onWeekends(at), openTheCurtains,
        onYourHomeScreen,
        onceItsLight, until(at), appsLock, lockName(1), lockName(6), bedWhenSleepy, often,
        whatWasUsed, whenYouFallAsleep, whenYouWake, source(.sleep(nights: 1)),
        source(.sleep(nights: 28)), source(.steps(days: 21)), source(.typed), mostDays,
        coffeeAfterLunch, firstNight, lockAt(at), kept(at), afewCups, fromYourAnswer,
        sleepLater("Fridays"), youSaidYes, youSaidKeep, youChose, youAddedIt,
        youTookItOut, started, ended, keptYourTimes, added(shared.dimTheLights),
        takenOut(shared.dimTheLights), byHand(.unlock, at, shared.wakeUp),
        byHand(.lastCoffee, at, shared.lastCoffee),
        byHand(.tomorrowsTasks, at, shared.writeTomorrowsTasks),
        situation(.justTheLock) ?? soFar,
      ]
  }
}
