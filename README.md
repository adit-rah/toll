# Tests of `TryPages`

Failed. Tests failed.

Commit `3f61248` · Xcode 27.2 · on macOS · 31 s · job 20261231T134135Z-c7023356

```
✘ Test everyPartIsOnOne() recorded an issue at LooksTests.swift:75:5: Expectation failed: Set(declared).subtracting(shown) == []
↳ add a page with it to ios/scripts/looks.txt
↳ Set(declared).subtracting(shown) == [] → false
↳   Set(declared).subtracting(shown) → ["done"]
✘ Test everyPartIsOnOne() failed after 0.096 seconds with 1 issue.
✘ Suite LooksTests failed after 0.096 seconds with 1 issue.
↳ /// The pages `ios/scripts/render.sh` draws as `looks`, built as the app's render builds them.
✘ Test run with 35 tests in 8 suites failed after 0.455 seconds with 1 issue.
Note: Some test targets reported failures:
  - TryPagesTests (Swift Testing)

```
