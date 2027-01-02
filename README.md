# Tests of `Start`

Failed. It took over 7 minutes, so it was stopped. Still running: `oneLookOpensTheLocksFileAFewTimesAtMost()`, `aNoteEndsAsTheTapWouldHave(_:)`, `aNoteGetsTheLocksOwnAnswer(_:_:)`, `theyAreNeverShutAgain(_:)`, `everyControlBetweenTheTouchAndItsAnswer()`, `itSeesTheSwitchThatJumped()`, `theyAreLockedAgainAllTheSame(_:isTaken:)`, `fourteenDaysAsSomeone()`, `theTimesAreTheClocksThere(zone:at:)`, `theFirstPageIsTrueWhateverChanged(_:_:)`, `everyCommandAPageCanSendHasAPartThatTakesIt()`, `theyStayOpenWhileIPhoneTakesTheTimer(_:)`, `aChangeIsMadeWholeOrNotAtAll(_:)`, `itEndsAsIfNothingWasSlow(_:)`, `everythingThatCanBeTappedIsKnownAndNoWayOutIsHeldBack()`, `theLastTapWinsOrTheyreTold(_:)`, `oneForTonightStaysOnHomeUntilAnswered(_:)`, `theWidgetAgreesWithTheLockForAWeekWithTheAppNeverOpenedAgain()`, `itAgreesAfterASkipALockByDayAndNewTimes()`, `anAlarmThatIsSetIsntSaidToHaveFailed(_:)`.

Commit `82dbbf6` · Xcode 27.2 · on macOS · 425 s · job 20270102T170858Z-b5ab50b0

```
✘ Test thePageComesWhenEverythingIsSlow() recorded an issue at OpeningBreakerTests.swift:184:7: Expectation failed: ContinuousClock.now - asked < .seconds(3)
↳ ContinuousClock.now - asked < .seconds(3) → false
↳   ContinuousClock.now - asked → 3.937045458 seconds
↳     _low → 3937045458000000000
↳     _high → 0
↳   .seconds(3) → 3.0 seconds
↳     _low → 3000000000000000000
↳     _high → 0
✘ Test theAppOpensAndOffersAWayOut(_:) recorded an issue with 1 argument step → .folders at NeverAnswersTests.swift:23:5: Expectation failed: app != nil
↳ it still waits for .folders
↳ app != nil → false
↳   app → nil
✘ Test theAppOpensAndOffersAWayOut(_:) recorded an issue with 1 argument step → .lock at NeverAnswersTests.swift:23:5: Expectation failed: app != nil
↳ it still waits for .lock
↳ app != nil → false
↳   app → nil
✘ Test theAppOpensAndOffersAWayOut(_:) recorded an issue with 1 argument step → .settings at NeverAnswersTests.swift:23:5: Expectation failed: app != nil
↳ it still waits for .settings
↳ app != nil → false
↳   app → nil
✘ Test aDeletionThatTakesLongHoldsNothingBack() recorded an issue at NeverAnswersTests.swift:76:19: Expectation failed: await soon(Task { await starter.start(at: now, in: calendar) }, within: limit)
↳ await soon(Task { await starter.start(at: now, in: calendar) }, within: limit) → nil
✘ Test aDeletionThatTakesLongHoldsNothingBack() failed after 5.163 seconds with 1 issue.
↳ /// Apps are still opened by hand meanwhile, and it's finished once, not twice.
✘ Test theAppOpensAndOffersAWayOut(_:) recorded an issue with 1 argument step → .earlier at NeverAnswersTests.swift:23:5: Expectation failed: app != nil
↳ it still waits for .earlier
↳ app != nil → false
↳   app → nil
✘ Test theAppOpensAndOffersAWayOut(_:) recorded an issue with 1 argument step → .earlierNights at NeverAnswersTests.swift:23:5: Expectation failed: app != nil
↳ it still waits for .earlierNights
↳ app != nil → false
↳   app → nil
✘ Test theAppOpensAndOffersAWayOut(_:) recorded an issue with 1 argument step → .places at NeverAnswersTests.swift:23:5: Expectation failed: app != nil
↳ it still waits for .places
↳ app != nil → false
↳   app → nil
✘ Test theAppOpensAndOffersAWayOut(_:) recorded an issue with 1 argument step → .keepSettings at NeverAnswersTests.swift:23:5: Expectation failed: app != nil
↳ it still waits for .keepSettings
↳ app != nil → false
↳   app → nil
✘ Test theAppOpensAndOffersAWayOut(_:) with 14 test cases failed after 5.169 seconds with 7 issues.
✘ Suite NeverAnswersTests failed after 5.919 seconds with 8 issues.
↳ /// An iPhone where one file never answers. The app opens all the same, and takes the silence neither
↳ /// for "there's nothing" nor for leave to write.
✘ Test homeDoesNotSayTheyPausedIt(_:) recorded an issue with 1 argument files → "v41-a" at OwnerTests.swift:42:5: Expectation failed: someone.pageID.rawValue == "setup-plan"
↳ someone.pageID.rawValue == "setup-plan" → false
↳   someone.pageID.rawValue → "setup-offers"
✘ Test homeDoesNotSayTheyPausedIt(_:) recorded an issue with 1 argument files → "v40-a" at OwnerTests.swift:42:5: Expectation failed: someone.pageID.rawValue == "setup-plan"
↳ someone.pageID.rawValue == "setup-plan" → false
↳   someone.pageID.rawValue → "setup-offers"
✘ Test onlyWhatIPhoneSaidIsWaitedForAndOnlyOnce() recorded an issue at AfterUpdateTests.swift:55:5: Expectation failed: later < .seconds(2)
↳ later < .seconds(2) → false
↳   later → 4.840112625 seconds
↳     _low → 4840112625000000000
↳     _high → 0
↳   .seconds(2) → 2.0 seconds
↳     _low → 2000000000000000000
↳     _high → 0
✘ Test onlyWhatIPhoneSaidIsWaitedForAndOnlyOnce() failed after 32.831 seconds with 1 issue.
↳ /// v0.4.0 didn't keep what iPhone had said, so the first opening after it waits for iPhone, once.
↳ /// An older plan file costs nothing by itself.
✘ Suite AfterUpdateTests failed after 32.870 seconds with 1 issue.
↳ /// An iPhone that v0.4.0 set up, opened by this version while iPhone is slow to answer.
✘ Test thePageComesWhenEverythingIsSlow() failed after 36.646 seconds with 1 issue.
↳ /// Everything is slower than it's waited for, one after the other. The page comes, and until then
↳ /// there's a way out.
✘ Suite OpeningBreakerTests failed after 36.655 seconds with 1 issue.
↳ /// The first opening after a restart, where one thing comes late or not at all.
✘ Test homeDoesNotSayTheyPausedIt(_:) with 2 test cases failed after 37.786 seconds with 2 issues.
↳ /// Apps chosen in setup, then closed at “Here’s your plan”, opened again
↳ /// and backed out of. Nobody paused anything.
✘ Suite OwnerTests failed after 37.791 seconds with 2 issues.
↳ /// An iPhone set up by v0.4.0 or v0.4.1, where no chosen app was ever kept, updated to this.
✘ Test aTapBeforeTheAnswersStays(_:_:) recorded an issue with 2 arguments command → .skipTonight, isClosed → false at FirstSecondBreakerTests.swift:36:5: Expectation failed: ContinuousClock.now - began < .seconds(1)
↳ ContinuousClock.now - began < .seconds(1) → false
↳   ContinuousClock.now - began → 6.653531833 seconds
↳     _low → 6653531833000000000
↳     _high → 0
↳   .seconds(1) → 1.0 seconds
↳     _low → 1000000000000000000
↳     _high → 0
✘ Test theOfferNamesTheTimeFromTheFirstLook() recorded an issue at EarlyStartReasonTests.swift:87:5: Expectation failed: offer?.detail?.text.contains(Self.reason) == true
↳ offer?.detail?.text.contains(Self.reason) == true → false
↳   offer?.detail?.text.contains(Self.reason) → nil
↳     some → true
✘ Test aYesMovesTheLockTonight(_:) recorded an issue with 1 argument offered → .earlyStart at OfferAnswerTests.swift:88:19: Issue recorded
↳ .earlyStart: no offer on Home, but nil
✘ Test theOfferNamesTheTimeFromTheFirstLook() failed after 97.250 seconds with 1 issue.
✘ Test aForgottenYesToScreenTimeIsOver() recorded an issue at HeardLateTests.swift:46:5: Expectation failed: someone.host.snapshot().allowed[.screenTime] == true
↳ someone.host.snapshot().allowed[.screenTime] == true → false
↳   someone.host.snapshot().allowed[.screenTime] → nil
↳     some → true
✘ Test aForgottenYesToScreenTimeIsOver() failed after 52.207 seconds with 1 issue.
↳ /// iPhone has forgotten what they said about Screen Time, and is asked twice as the app opens.
✘ Test aYesMovesTheLockTonight(_:) recorded an issue with 1 argument offered → .lateEvent at OfferAnswerTests.swift:88:19: Issue recorded
↳ .lateEvent: no offer on Home, but nil
✘ Suite EarlyStartReasonTests failed after 157.342 seconds with 1 issue.
↳ /// An early start in the calendar is offered with its reason.
✘ Suite HeardLateTests failed after 172.604 seconds with 1 issue.
↳ /// What the lock or iPhone says long after it was asked, or doesn't say any more.
✘ Test aTapBeforeTheAnswersStays(_:_:) recorded an issue with 2 arguments command → .setRules(Promises.NightRules(unlocksAWeek: Optional(5), onlyAtHome: false)), isClosed → false at FirstSecondBreakerTests.swift:36:5: Expectation failed: ContinuousClock.now - began < .seconds(1)
↳ ContinuousClock.now - began < .seconds(1) → false
↳   ContinuousClock.now - began → 5.31634475 seconds
↳     _low → 5316344750000000000
↳     _high → 0
↳   .seconds(1) → 1.0 seconds
↳     _low → 1000000000000000000
↳     _high → 0
✘ Test aYesMovesTheLockTonight(_:) with 3 test cases failed after 193.550 seconds with 2 issues.
✘ Test aTapBeforeTheAnswersStays(_:_:) with 6 test cases failed after 249.893 seconds with 2 issues.
```
