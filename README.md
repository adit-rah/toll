# Tests of `Stage`, filter `UnseenDrawnTests InEveryStepDrawnTests BetweenPagesDrawnTests EmptyDrawnTests`

Failed. Tests failed.

Commit `23e85d3` · Xcode 27.2 · on macOS · 137 s · job 20270101T044823Z-f6fac356

```
✘ Test aDoubleTapThatClosesAPageOpensNoTab(less:apart:) recorded an issue with 2 arguments less → false, apart → 250 at UnseenDrawnTests.swift:68:7: Expectation failed: phone.now.stage?.pageID == .tonight
↳ phone.now.stage?.pageID == .tonight → false
↳   phone.now.stage?.pageID → PageID(rawValue: "settings")
↳     some → PageID(rawValue: "settings")
↳       rawValue → "settings"
↳   .tonight → PageID(rawValue: "tonight")
↳     some → PageID(rawValue: "tonight")
↳       rawValue → "tonight"
✘ Test aDoubleTapThatClosesAPageOpensNoTab(less:apart:) with 6 test cases failed after 26.030 seconds with 1 issue.
↳ /// A tap anywhere closes some pages, also where the tabs are on the next page. The second half of a
↳ /// double tap isn't meant for them.
✘ Test aTabTappedAfterClosingAPageAnswers(less:_:) recorded an issue with 2 arguments less → true, first → (196.0, 200) at UnseenDrawnTests.swift:87:7: Expectation failed: phone.now.stage?.pageID == .settings
↳ phone.now.stage?.pageID == .settings → false
↳   phone.now.stage?.pageID → PageID(rawValue: "tonight")
↳     some → PageID(rawValue: "tonight")
↳       rawValue → "tonight"
↳   .settings → PageID(rawValue: "settings")
↳     some → PageID(rawValue: "settings")
↳       rawValue → "settings"
✘ Test aTabTappedAfterClosingAPageAnswers(less:_:) recorded an issue with 2 arguments less → true, first → (333.0, 330) at UnseenDrawnTests.swift:87:7: Expectation failed: phone.now.stage?.pageID == .settings
↳ phone.now.stage?.pageID == .settings → false
↳   phone.now.stage?.pageID → PageID(rawValue: "tonight")
↳     some → PageID(rawValue: "tonight")
↳       rawValue → "tonight"
↳   .settings → PageID(rawValue: "settings")
↳     some → PageID(rawValue: "settings")
↳       rawValue → "settings"
✘ Test aTabTappedAfterClosingAPageAnswers(less:_:) with 6 test cases failed after 25.777 seconds with 2 issues.
↳ /// One that's meant for the tab: somewhere else on the screen, or not as soon.
✘ Suite UnseenDrawnTests failed after 125.876 seconds with 3 issues.
↳ /// With Reduce Motion the next page waits unseen for a moment. Nobody can touch what they don't see, and
↳ /// VoiceOver always has a page.
✘ Test run with 15 tests in 4 suites failed after 125.876 seconds with 3 issues.
Note: Some test targets reported failures:
  - StageTests (Swift Testing)

```
