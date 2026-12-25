# Tests of `Start`, filter `SamplesTests NothingForgottenTests FriendsOnDiskTests PlanOnDiskTests`

Failed. Tests failed.

Commit `6e5de22` · Xcode 27.2 · on macOS · 11 s · job 20261225T224822Z-125a4c25

```
✘ Test oneBrokenValueCostsItsEntry() recorded an issue at SamplesTests.swift:96:25: Expectation failed: try one.read(file)
↳ try one.read(file) → nil
✘ Test oneBrokenValueCostsItsEntry() failed after 0.007 seconds with 1 issue.
↳ /// Each value in turn holds something nobody expects.
✘ Test whatIsTakenAwayHasAStep() recorded an issue at SamplesTests.swift:79:9: Expectation failed: now > was
↳ plan.json 2 needs the next schema and a step, for ["added[]: text", "answers.alarm: yes or no", "answers.awakeStops: yes or no", "answers.bedTime.minutes: whole number", "answers.coffee: text", "answers.easyStart: yes or no", "answers.enough: yes or no", "answers.health: yes or no", "answers.justTheLock: yes or no", "answers.keepsUp[]: text", "answers.lieAwake: yes or no", "answers.monthlyReview
↳ now > was → false
↳   now → 1.0
↳   was → 9.0
✘ Test whatIsTakenAwayHasAStep() failed after 0.026 seconds with 1 issue.
↳ /// A field that's gone or holds something else now can't be read from an older file without a step.
✘ Test everySampleStillOpensWithNothingLeftOut() recorded an issue at SamplesTests.swift:65:9: Expectation failed: read?.lost == []
↳ plan.json 1
↳ read?.lost == [] → false
↳   read?.lost → nil
↳     some → []
✘ Test everySampleStillOpensWithNothingLeftOut() failed after 0.047 seconds with 1 issue.
✘ Suite SamplesTests failed after 1.981 seconds with 3 issues.
✘ Test run with 16 tests in 4 suites failed after 4.718 seconds with 3 issues.
Note: Some test targets reported failures:
  - KeptTests (Swift Testing)

```
