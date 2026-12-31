# Tests of `Screens`, filter `HomePagesTests LockedPagesTests MorningPagesTests RealLockTests WaysInTests AllPagesTests`

Failed. It took over 7 minutes, so it was stopped. Still running: `lastCoffeeIsThereAllMorning()`, `fromTheUnlockToNoonTonightIsTheEveningAhead(person:)`, `pausedToADayListsTheAlarmAndTheDayItStartsAgain()`, `inTheMorningThisEveningsLockNeedsNoDay()`, `skippingWithAnAlarmSaysItStillRings()`, `aFullWeekIsSaidOnMondayUntilItIsPutAway()`, `bothButtonsPutItAwayAndOneStopsTheWaiting()`, `theLockAndTheWayOutAreNeverHidden()`, `aPlanWithTomorrowsTasksListsThem()`, `eachCanBeHidden()`, `nothingIsWrongWithAnySentence()`, `sameAsTheWidgetAtEveryMinute(person:morning:)`, `aChoiceAboutTheWeekLosesNothingElse()`, `inTheFiveMinutesHomeGivesNoClockTimeToWorkOut()`, `theDayMeetsEveryLineItCompares()`, `oneAtATimeInThisOrder()`, `theLandNeverHoldsMoreThanItsRoom()`, `afterSkippingBothGiveTomorrowsTime()`, `lastNightHasNoHandleAndCanStillBeHidden()`, `atNightOnlyTheLocksAnswerIsSaid()`.

Commit `3db347d` · Xcode 27.2 · on macOS · 425 s · job 20261231T095724Z-ed766b42

```
✘ Test everythingTurnedOnCanBeTurnedOff() recorded an issue at WaysInTests.swift:42:9: Expectation failed: found.withLock { $0[index] } == true
↳ free time: nothing turns it off
↳ found.withLock { $0[index] } == true → false
↳   found.withLock { $0[index] } → false
↳     some → false
↳     some → true
✘ Test everythingTurnedOnCanBeTurnedOff() failed after 52.062 seconds with 1 issue.
✘ Suite WaysInTests failed after 67.517 seconds with 1 issue.
↳ /// Each page's own tests open it directly. These come in the ways someone can.
✘ Test run with 12 tests in 4 suites failed after 145.054 seconds with 1 issue.
```
