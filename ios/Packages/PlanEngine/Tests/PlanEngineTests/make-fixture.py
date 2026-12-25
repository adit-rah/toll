#!/usr/bin/env python3
"""Writes Fixtures/cases.json by running the plan tester, which lives outside this repo.

  python3 -I make-fixture.py <folder of the tester>

Only numbers, times and the tester's results are kept, under the plain names below.
"""
import contextlib
import io
import json
import sys
from pathlib import Path

NAMES = [
    "evening lines", "after one step", "after six steps", "easy start", "asleep after midnight",
    "cannot stop thinking", "asleep after 3 am", "up before light", "sleeps in the day", "curtains",
    "weekend capped", "weekend uncapped", "late nights", "across midnight", "too few nights",
    "few weekends", "no usual time", "early start", "very early start", "late event",
    "late and early", "event well before", "clocks forward", "clocks back", "skipped hour",
    "nights in another zone", "read on the wrong clock", "one a day and one a night", "lock reminder",
    "lock by hand", "tasks by hand", "one change at a time", "thinking and losing track",
    "not sleepy yet", "every answer", "follows the lock", "does not follow", "no hold on the check",
    "always keeps", "weeks not good", "trouble sleeping", "sleeps enough", "typed times",
    "very short nights",
]

tester = Path(sys.argv[1]).resolve()
sys.path.insert(0, str(tester))
sys.dont_write_bytecode = True
import oneoff  # noqa: E402
import plan  # noqa: E402

log = []


def record(kind, function, pack):
    def wrapped(*args, **kwargs):
        log.append((kind, pack(*args, **kwargs)))
        return function(*args, **kwargs)
    return wrapped


def person(p):
    return {"asleep": p.asleep, "wake": p.wake, "weekendAsleep": p.we_asleep, "weekendWake": p.we_wake,
            "answers": sorted(p.answers), "coffee": p.coffee, "outside": p.outside, "day": p.night_shift,
            "easy": p.easy_start, "own": dict(p.own)}


def nights(ns):
    groups = {}
    for n in ns:
        groups[n] = groups.get(n, 0) + 1
    return [{"weekend": w, "asleep": a, "wake": b, "count": c} for (w, a, b), c in groups.items()]


lines = record("plan", plan.lines,
               lambda p, rules, weekend=False, shift=0: {"person": person(p), "weekend": weekend, "shift": shift})
# The tester's modules share some functions by name, so each is replaced wherever it was imported.
ours = [m for m in sys.modules.values() if str(getattr(m, "__file__", "") or "").startswith(str(tester))]


def replace(name, function):
    for module in ours:
        if hasattr(module, name):
            setattr(module, name, function)


replace("lines", lines)
oneoff.tonight = record("tonight", oneoff.tonight,
                        lambda lock, wake, first=None, last_end=None:
                        {"lock": lock, "wake": wake, "first": first, "lastEnd": last_end})
oneoff.clock_change = record("clocks", oneoff.clock_change, lambda lock, forward=True: {"lock": lock, "forward": forward})
oneoff.real = record("skipped", oneoff.real,
                     lambda day, minute, zone: {"date": [day.year, day.month, day.day], "lock": minute, "zone": zone})
oneoff.usual_in = record("zones", oneoff.usual_in,
                         lambda ns, zone=None: {"instants": [int(t.timestamp()) for t, _ in ns], "zone": ns[0][1],
                                                "phone": zone or "Asia/Tokyo"})
oneoff.reminders = record("reminders", oneoff.reminders,
                          lambda wanted, literal: {"wanted": [{"at": t, "name": n} for t, n in wanted]})
oneoff.nights_with_reminder = record("ignored", oneoff.nights_with_reminder, lambda n, literal: {"nights": n})
oneoff.one_change = record("order", oneoff.one_change, lambda wanted: {"wanted": wanted})
oneoff.setup = record("setup", oneoff.setup,
                      lambda answers, lies_awake=False, usual_sleep=380:
                      {"answers": sorted(answers), "liesAwake": lies_awake, "sleep": usual_sleep})
replace("usual", record("usual", plan.usual, lambda ns, rules: {"nights": nights(ns)}))

source = (tester / "cases.py").read_text()


def weeks_recorder(weeks):
    def wrapped(p, onset, n, wake=7 * 60, rules=None, yes=lambda o: True, sleep=True, stayed=7, wants_more=False):
        entry = {"asleep": p.asleep, "wake": wake, "answers": sorted(p.answers), "weeks": n,
                 "follows": onset(90) / 90, "yes": yes("earlier"), "data": sleep, "stayed": stayed,
                 "fault": rules is not None and rules.literal}
        args = [p, onset, n, wake]
        kwargs = dict(yes=yes, sleep=sleep, stayed=stayed, wants_more=wants_more)
        if rules is not None:
            kwargs["rules"] = rules
        out = weeks(*args, **kwargs)
        log.append(("weeks", entry))
        return out
    return wrapped


marker = "\nS = lambda"
assert marker in source
source = source.replace(marker, "\nweeks = weeks_recorder(weeks)\nS = lambda", 1)
# The names a case imports must be the recording ones.
space = {"__name__": "cases", "weeks_recorder": weeks_recorder}
rows = []
head, sep, tail = source.partition("\ndef case(")
exec(compile(head, "cases", "exec"), space)


def case(who, rule, got, want):
    number = len(rows) + 1
    kind, inputs = log[-1]
    # Each case is told apart by the last thing it asked the tester.
    if any(k == "weeks" for k, _ in log):
        kind, inputs = [e for e in log if e[0] == "weeks"][-1]
    elif any(k == "usual" for k, _ in log):
        kind, inputs = [e for e in log if e[0] == "usual"][-1]
    fault = rule == "shows the fault" or bool(inputs.get("fault"))
    rows.append({"number": number, "name": f"case {number:02d}: {NAMES[number - 1]}", "kind": kind,
                 "in": inputs, "out": str(got), "fault": fault})
    assert got == want, number
    log.clear()


space["case"] = case
exec(compile(tail[tail.index("\ndef plan("):], "cases", "exec"), space)

assert len(rows) == len(NAMES) == 44, len(rows)
# Number 29 is about which reminders count as ignored, which another part covers.
rows = [r for r in rows if r["number"] != 29]
out = Path(__file__).resolve().parent / "Fixtures" / "cases.json"
out.write_text("[\n" + ",\n".join(json.dumps(r, separators=(",", ":")) for r in rows) + "\n]\n")
print(len(rows), "cases written")
