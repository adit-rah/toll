# PlanEngine

Works out every time in the plan, says why, and asks before anything moves. `PlanEngine` holds the
rules; `PlanEngineDevice` keeps `plan.json`.

- `Tests/PlanEngineTests/Fixtures/cases.json` holds worked examples, numbered. `make-fixture.py` writes it.
- Which reminders count as ignored is a rule of the Messages part, so example 29 is covered there.
