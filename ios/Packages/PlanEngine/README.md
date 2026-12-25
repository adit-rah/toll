# PlanEngine

Works out every time in the plan, says why, and asks before anything moves. `PlanEngine` holds the
rules; `PlanEngineDevice` keeps `plan.json`.

- `Tests/PlanEngineTests/Fixtures/cases.json` holds worked examples, numbered. `make-fixture.py` writes it.
- Which reminders count as ignored is a rule of the Messages part, so example 29 is covered there.
- The tests live 100 made-up people. `PEOPLE=1000` lives them all, best built for release:
  `PEOPLE=1000 swift test -c release -Xswiftc -enable-testing`.
- The health question has one rule, `HealthAnswer` in Promises. Ask it there, never work it out again.
