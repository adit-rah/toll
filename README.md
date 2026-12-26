# Tests of `Screens`

Failed. Tests failed.

Commit `340a250` · Xcode 27.2 · on macOS · 368 s · job 20261226T160349Z-f0652597

```
✘ Test nothingIsWrongAndTheseAreAllItsDoors() recorded an issue at RobotTests.swift:78:5: Expectation failed: Set(opens.subtracting(mine).map(\.rawValue)) == [
        "tonight", "locked-apps", "lock-times", "setup", "setup-times", "setup-keeps-up",
        "health-check", "just-the-lock", "free-time", "windows", "friends-settings",
        "help-with-sleep", "tell-us", "new-baby", "hard-time", "shifts",
        "something-big", "ramadan", "facts-from",
      ]
↳ Set(opens.subtracting(mine).map(\.rawValue)) == [
          "tonight", "locked-apps", "lock-times", "setup", "setup-times", "setup-keeps-up",
          "health-check", "just-the-lock", "free-time", "windows", "friends-settings",
          "help-with-sleep", "tell-us", "new-baby", "hard-time", "shifts",
          "something-big", "ramadan", "facts-from",
        ] → false
↳   Set(opens.subtracting(mine).map(\.rawValue)) → ["windows-restored", "friends-settings", "windows", "locked-apps", "lock-times", "help-with-sleep", "tell-us", "setup-times", "facts-from", "something-big", "setup", "setup-keeps-up", "tonight", "just-the-lock", "health-check", "ramadan", "shifts", "hard-time", "free-time", "new-baby"]
↳   [
            "tonight", "locked-apps", "lock-times", "setup", "setup-times", "setup-keeps-up",
            "health-check", "just-the-lock", "free-time", "windows", "friends-settings",
            "help-with-sleep", "tell-us", "new-baby", "hard-time", "shifts",
            "something-big", "ramadan", "facts-from",
          ] → ["setup-keeps-up", "tell-us", "new-baby", "hard-time", "something-big", "just-the-lock", "facts-from", "tonight", "lock-times", "windows", "setup-times", "health-check", "locked-apps", "free-time", "friends-settings", "ramadan", "help-with-sleep", "setup", "shifts"]
✘ Test nothingIsWrongAndTheseAreAllItsDoors() failed after 2.682 seconds with 1 issue.
✘ Suite RobotTests failed after 2.683 seconds with 1 issue.
↳ /// The robot again, at the moments only these pages know: something deleted, someone ill or away, and
↳ /// everything there is to know about someone.
✘ Test run with 86 tests in 11 suites failed after 2.683 seconds with 1 issue.
```
