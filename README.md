# Tests of `TryPages`

Failed. Tests failed.

Commit `2033912` · Xcode 27.2 · on macOS · 143 s · job 20261231T095325Z-47156324

```
✘ Test everyPartIsOnOne() recorded an issue at LooksTests.swift:75:5: Expectation failed: Set(declared).subtracting(shown) == []
↳ add a page with it to ios/scripts/looks.txt
↳ Set(declared).subtracting(shown) == [] → false
↳   Set(declared).subtracting(shown) → ["pair", "smallHeading"]
✘ Test everyPartIsOnOne() failed after 0.295 seconds with 1 issue.
✘ Suite LooksTests failed after 0.454 seconds with 1 issue.
↳ /// The pages `ios/scripts/render.sh` draws as `looks`, built as the app's render builds them.
✘ Test run with 29 tests in 6 suites failed after 0.983 seconds with 1 issue.
Note: Some test targets reported failures:
  - TryPagesTests (Swift Testing)

```
