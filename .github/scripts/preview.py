#!/usr/bin/env python3
"""May the second app's build go to TestFlight (docs/preview-app.md)? Uses xcode-cloud.py's key and calls.

  preview.py check    writes send=true or send=false to $GITHUB_OUTPUT; exit 1 if a setting is unsafe
  preview.py verify   exit 1 unless the newest uploaded build is for internal testing only

Nothing here starts a build or changes App Store Connect.
"""

import datetime
import importlib.util
import os
import pathlib
import sys

spec = importlib.util.spec_from_file_location("xc", pathlib.Path(__file__).with_name("xcode-cloud.py"))
xc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(xc)

BUNDLE_ID = "com.advan.toll.next"
PREFIX = "next-"
# The month's free compute is 25 hours. Past this many used, by any app, the second app waits, so
# today's releases keep the rest.
STOP_AT_HOURS = 18


def catches(condition: dict | None) -> bool:
    """Would a workflow with this tag condition build a `next-` tag?"""
    if not condition:
        return False
    source = condition.get("source") or {}
    if source.get("isAllMatch"):
        return True
    return any(
        PREFIX.startswith(p["pattern"]) if p.get("isPrefix") and not p["pattern"].startswith(PREFIX)
        else p["pattern"].startswith(PREFIX)
        for p in source.get("patterns") or [])


def unsafe(own: list[dict], others: list[dict]) -> list[str]:
    """What stops a send, given the attributes of the second app's workflows and of everyone else's."""
    problems = []
    live = [w for w in own if w.get("isEnabled")]
    builders = [w for w in live if catches(w.get("tagStartCondition"))]
    if not builders:
        problems.append("No workflow of the second app starts on tags beginning with next-.")
    for w in live:
        name = w.get("name")
        for key in ("branchStartCondition", "pullRequestStartCondition", "scheduledStartCondition"):
            if w.get(key):
                problems.append(f"Workflow “{name}” starts builds on its own ({key}); remove that.")
        archives = [a for a in w.get("actions") or [] if a.get("actionType") == "ARCHIVE"]
        if w in builders and not archives:
            problems.append(f"Workflow “{name}” has no Archive action.")
        if any(a.get("buildDistributionAudience") != "INTERNAL_ONLY" for a in archives):
            problems.append(f"Workflow “{name}”: set Archive to TestFlight (Internal Testing Only).")
    for w in others:
        if w.get("isEnabled") and catches(w.get("tagStartCondition")):
            problems.append(f"Another workflow, “{w.get('name')}”, would build next- tags too; "
                            "make it start on tags beginning with v.")
    return problems


def when(text: str) -> datetime.datetime:
    return datetime.datetime.fromisoformat(text.replace("Z", "+00:00"))


def hours(actions: list[dict], now: datetime.datetime) -> float:
    """Compute time: each action counts by itself, and one still running counts up to now."""
    return sum(
        ((when(a["finishedDate"]) if a.get("finishedDate") else now) - when(a["startedDate"])).total_seconds()
        for a in actions if a.get("startedDate")) / 3600


def used_this_month(products: list[dict]) -> float:
    now = datetime.datetime.now(datetime.timezone.utc)
    total = 0.0
    for product in products:
        for run in xc.every(f"/v1/ciProducts/{product['id']}/buildRuns?limit=200")[0]:
            created = run["attributes"].get("createdDate")
            if created and when(created).strftime("%Y-%m") == now.strftime("%Y-%m"):
                actions = xc.every(f"/v1/ciBuildRuns/{run['id']}/actions?limit=200")[0]
                total += hours([a["attributes"] for a in actions], now)
    return total


def workflows(product: str) -> list[dict]:
    return [w["attributes"] for w in xc.every(f"/v1/ciProducts/{product}/workflows?limit=200")[0]]


def app_id() -> str | None:
    apps = xc.call(f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
    # The filter matches beginnings too.
    return next((a["id"] for a in apps if a["attributes"].get("bundleId") == BUNDLE_ID), None)


def answer(send: bool, why: str) -> None:
    xc.say(why)
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a") as out:
            out.write(f"send={'true' if send else 'false'}\n")


def check() -> int:
    app = app_id()
    if not app:
        answer(False, "Nothing sent: the second app isn't in App Store Connect yet (docs/preview-app.md).")
        return 0
    products = xc.every("/v1/ciProducts?limit=200&include=app")[0]
    mine = [p for p in products
            if ((p["relationships"].get("app") or {}).get("data") or {}).get("id") == app]
    if not mine:
        answer(False, "Nothing sent: the second app has no Xcode Cloud workflow yet (docs/preview-app.md).")
        return 0
    others = [w for p in products if p not in mine for w in workflows(p["id"])]
    problems = unsafe([w for p in mine for w in workflows(p["id"])], others)
    if problems:
        for problem in problems:
            print(f"::error::{problem}", flush=True)
        answer(False, "Nothing sent:\n" + "\n".join(f"- {p}" for p in problems))
        return 1
    used = used_this_month(products)
    if used >= STOP_AT_HOURS:
        answer(False, f"Nothing sent: {used:.1f} Xcode Cloud hours used this month, and the second app "
                      f"stops at {STOP_AT_HOURS}.")
        return 0
    if xc.audience(app):
        answer(False, "Nothing sent: see above.")
        return 1
    answer(True, f"Sending. {used:.1f} Xcode Cloud hours used this month.")
    return 0


def verify() -> int:
    app = app_id()
    builds = xc.call(f"/v1/builds?filter[app]={app}&sort=-uploadedDate&limit=1")["data"] if app else []
    kind = builds[0]["attributes"].get("buildAudienceType") if builds else None
    if kind == "INTERNAL_ONLY":
        xc.say("The build is for internal testing only.")
        return 0
    xc.say(f"The newest build says {kind}, not INTERNAL_ONLY. Expire it in TestFlight.")
    return 1


if __name__ == "__main__":
    try:
        code = verify() if sys.argv[1:] == ["verify"] else check()
    finally:
        if os.environ.get("GITHUB_STEP_SUMMARY") and xc.summary:
            with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as out:
                out.write("\n".join(xc.summary) + "\n")
    sys.exit(code)
