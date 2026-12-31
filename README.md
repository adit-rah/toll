# Tests of `Stage`, filter `EmptyDrawnTests`

Failed. Tests failed.

Commit `1a3fb6c` · Xcode 27.2 · on macOS · 81 s · job 20261231T231329Z-da30c5b6

```
✘ Test hardlyAMomentWithNothingOnTheScreen(_:draws:) recorded an issue with 2 arguments pages → (Promises.PageID(rawValue: "tonight"), Promises.PageID(rawValue: "question")), draws → 0.3 at EmptyDrawnTests.swift:57:7: Expectation failed: try #require(empty.min()) < 0.15
↳ empty for 413, 398, 398, 398, 400 ms
↳ try #require(empty.min()) < 0.15 → <not evaluated>
✘ Test hardlyAMomentWithNothingOnTheScreen(_:draws:) recorded an issue with 2 arguments pages → (Promises.PageID(rawValue: "question"), Promises.PageID(rawValue: "tonight")), draws → 0.3 at EmptyDrawnTests.swift:57:7: Expectation failed: try #require(empty.min()) < 0.15
↳ empty for 421, 362, 361, 431, 363 ms
↳ try #require(empty.min()) < 0.15 → <not evaluated>
✘ Test hardlyAMomentWithNothingOnTheScreen(_:draws:) with 4 test cases failed after 70.080 seconds with 2 issues.
↳ /// The shortest of five, since a Mac with much to do adds to some of them. What a page's own drawing
↳ /// adds is in every one.
✘ Suite EmptyDrawnTests failed after 70.080 seconds with 2 issues.
↳ /// With Reduce Motion there's a moment between two pages with nothing on the screen. A page that takes
↳ /// long to be drawn doesn't make it longer.
✘ Test run with 1 test in 1 suite failed after 70.080 seconds with 2 issues.
Note: Some test targets reported failures:
  - StageTests (Swift Testing)

```
