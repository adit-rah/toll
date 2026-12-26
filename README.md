# Tests of `Start`, filter `ShopBreakerKeeper`

Failed. Tests failed.

Commit `0baa423` · Xcode 27.2 · on macOS · 20 s · job 20261226T002211Z-402cec71

```
✘ Test theFriendsFreeWindowIsNotAnsweredAsChosenWhenItWasNot() recorded an issue at ShopBreakerTests.swift:210:5: Expectation failed: answer != .done
↳ // The page sends the friends' part "chosen" right after this, which uses the offer up.
↳ answer != .done → false
↳   answer → .done
↳     some → .done
↳     some → .done
✘ Test theFriendsFreeWindowIsNotAnsweredAsChosenWhenItWasNot() failed after 0.007 seconds with 1 issue.
✘ Test aChoiceMadeAfterTheShopClosedIsNotAnsweredAsChosen() recorded an issue at ShopBreakerTests.swift:220:5: Expectation failed: answer != .done
↳ answer != .done → false
↳   answer → .done
↳     some → .done
↳     some → .done
✘ Test aChoiceMadeAfterTheShopClosedIsNotAnsweredAsChosen() failed after 0.008 seconds with 1 issue.
✘ Test aDamagedFileDoesNotStopEverythingBeingSavedForGood() recorded an issue at ShopBreakerTests.swift:199:5: Expectation failed: till.shown(till.keeper()).window == lake
↳ till.shown(till.keeper()).window == lake → false
↳   till.shown(till.keeper()).window → WindowID(rawValue: "roofs")
↳     rawValue → "roofs"
↳   lake → WindowID(rawValue: "lake")
↳     rawValue → "lake"
✘ Test aDamagedFileDoesNotStopEverythingBeingSavedForGood() failed after 0.034 seconds with 1 issue.
✘ Test aGiftGoesToTheFriendItWasPaidFor() recorded an issue at ShopBreakerTests.swift:165:5: Expectation failed: carrier.carried == [second]
↳ carrier.carried == [second] → false
↳   carrier.carried → [8C06F48A-4C68-44DD-9B2F-B137414D262C]
↳   [second] → [EFCF1101-EC99-4940-B7AC-97FEF27E4FB7]
✘ Test aGiftGoesToTheFriendItWasPaidFor() failed after 0.046 seconds with 1 issue.
✘ Test noMoneyIsTakenForAGiftWhoseFriendCannotBeSaved() recorded an issue at ShopBreakerTests.swift:188:5: Expectation failed: till.store.state.withLock { $0.charged } == 0
↳ till.store.state.withLock { $0.charged } == 0 → false
↳   till.store.state.withLock { $0.charged } → 1
✘ Test noMoneyIsTakenForAGiftWhoseFriendCannotBeSaved() failed after 0.047 seconds with 1 issue.
✘ Test aRemovedFriendsGiftDoesNotHoldBackTheNextOne() recorded an issue at ShopBreakerTests.swift:178:5: Expectation failed: carrier.carried.contains(other)
↳ carrier.carried.contains(other) → false
↳   carrier.carried → []
↳   other → 5A6CCF35-1CFE-4D1C-857F-6AEC0589B8AF
✘ Test aRemovedFriendsGiftDoesNotHoldBackTheNextOne() failed after 0.047 seconds with 1 issue.
✘ Test theNightCountNeverGoesBackWhenAnotherIPhoneHasCountedMore() recorded an issue at ShopBreakerTests.swift:249:5: Expectation failed: after.count >= 45
↳ after.count >= 45 → false
↳   after.count → 2
✘ Test theNightCountNeverGoesBackWhenAnotherIPhoneHasCountedMore() recorded an issue at ShopBreakerTests.swift:250:5: Expectation failed: after.used == 1
↳ after.used == 1 → false
↳   after.used → 0
✘ Test theNightCountNeverGoesBackWhenAnotherIPhoneHasCountedMore() failed after 0.050 seconds with 2 issues.
✘ Test aPurchaseThatArrivedByItselfIsNoLongerSaidToHaveFailed() recorded an issue at ShopBreakerTests.swift:263:5: Expectation failed: till.shelf(keeper).outcome?.kind != .failed
↳ till.shelf(keeper).outcome?.kind != .failed → false
↳   till.shelf(keeper).outcome?.kind → .failed
↳     some → .failed
↳     some → .failed
✘ Test aPurchaseThatArrivedByItselfIsNoLongerSaidToHaveFailed() failed after 0.051 seconds with 1 issue.
✘ Test aGiftTheKeychainRefusedIsSavedAtTheNextChance() recorded an issue at ShopBreakerTests.swift:234:5: Expectation failed: till.cloud.state.withLock { $0.items["window-gift.lake"] } != nil
↳ till.cloud.state.withLock { $0.items["window-gift.lake"] } != nil → false
↳   till.cloud.state.withLock { $0.items["window-gift.lake"] } → nil
✘ Test aGiftTheKeychainRefusedIsSavedAtTheNextChance() failed after 0.053 seconds with 1 issue.
✘ Suite ShopBreakerKeeper failed after 0.053 seconds with 10 issues.
✘ Test run with 9 tests in 1 suite failed after 0.054 seconds with 10 issues.
Note: Some test targets reported failures:
  - StartTests (Swift Testing)

```
