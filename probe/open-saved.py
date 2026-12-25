"""Writes the saved files to open the app on, one folder each."""
import datetime as dt, json, pathlib, sys

root, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
fixtures = root / "ios/Packages/TollCore/Tests/TollCoreTests/Fixtures"
now = dt.datetime.now(dt.timezone.utc).replace(microsecond=0)
iso = lambda d: d.strftime("%Y-%m-%dT%H:%M:%SZ")
past = [json.loads(l) for l in (fixtures / "nights/past.jsonl").read_text().splitlines()]


def nights(count):
    lines = []
    for back in range(count, 0, -1):
        start = (now - dt.timedelta(days=back)).replace(hour=22, minute=30, second=0)
        end = start + dt.timedelta(hours=8, minutes=30)
        if end > now: continue
        line = dict(past[1], night=start.strftime("%Y-%m-%d"), planned_bedtime=iso(start), bed=iso(start),
                    planned_wake=iso(end), block_start=iso(start - dt.timedelta(minutes=15)), block_end=iso(end))
        lines.append(json.dumps(line))
    return "\n".join(lines) + "\n"


def log(count):
    lines = []
    for back in range(count, 0, -1):
        at = now - dt.timedelta(minutes=9 * back)
        on = at.hour >= 22 or at.hour < 7
        lines.append(json.dumps({"at": iso(at), "cause": "foreground" if back % 5 else "sweepStart", "blockOn": on, "changed": back % 50 == 0,
                                 "home": True, "inWindow": on, "entitled": True, "active": ["sleep"] if on else [], "screenTime": True}))
    return "\n".join(lines) + "\n"


def save(name, state, count=0, lines=0):
    folder = out / name
    folder.mkdir(parents=True)
    (folder / "state.json").write_text(state if isinstance(state, str) else json.dumps(state))
    if count: (folder / "nights.jsonl").write_text(nights(count))
    if lines: (folder / "transitions.jsonl").write_text(log(lines))


(out / "00-new").mkdir(parents=True)
for file in sorted((fixtures / "state").glob("*.json")): save("raw-" + file.stem, file.read_text())


def recent(days, **trial):
    s = json.loads((fixtures / "state/v15.json").read_text())
    began = iso(now - dt.timedelta(days=days))
    s.update(setupFinishedAt=began, runtime={}, pending={}, pendingPlaces={}, offs=[], supplies={}, flows={}, presence={}, location="scheduleOnly")
    for key in ("door", "doorAskedAt", "doorAskedFor", "recoveredAt", "lastNightSeen"): s.pop(key, None)
    s["trial"] = dict({"start": began, "entitled": True, "purchased": False}, **trial)
    for side in ("gap", "after"):
        s[side].pop("pending", None); s[side].pop("change", None); s[side].pop("frozenThrough", None)
        s[side].update(history=[], tally={"nights": [], "pausesInGap": 0, "screenTimeOff": False, "week": iso(now - dt.timedelta(days=7))})
    s["blocks"] = s["blocks"][:1]
    s["blocks"][0].pop("place", None)
    return s


def hours(state, start, end):
    state["blocks"][0]["schedule"]["rules"][0]["window"] = {"start": start, "end": end}
    return state


clock = lambda minutes: (now + dt.timedelta(minutes=minutes)).strftime("%H:%M")
save("recent-free", recent(3), 3, 300)
save("recent-ended", recent(9), 9, 2000)
save("recent-bought", recent(9, purchased=True), 9, 2000)
save("recent-old-bought", recent(38, purchased=True), 400, 2600)
save("locked-now", hours(recent(3), clock(-120), clock(300)), 3, 300)
save("locked-now-bought", hours(recent(38, purchased=True), clock(-120), clock(300)), 38, 2000)
save("before-lock", hours(recent(3), clock(35), clock(500)), 3, 300)
save("morning", hours(recent(9, purchased=True), clock(-500), clock(-20)), 9, 2000)
