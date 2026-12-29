#!/usr/bin/env python3
"""Whether Home keeps its tab bar, at several moments, for two builds of the app.

usage: tabbar.py <tag|fresh> <old.app> <new.app> <out>
"""
import shutil, sys, time

import update as u

KIND = u.TAG
ONWARD = ["Continue without locking", "Start without locking", "Get started", "Enter my times", "Use these times", "I’m not sure", "Not treated", "No", "Allow Screen Time", "Choose apps", "Use these days", "Start", "I’m done", "Add later", "Continue", "Next", "Not now", "Skip", "Start tonight", "Done", "OK", "Save",
          "Just the lock", "Lock my apps, nothing else", "Skip for now", "Use these times", "Looks right"]


def nodes(udid):
    import json
    try:
        top = json.loads(u.run("axe", "describe-ui", "--udid", udid, timeout=120))
    except Exception:
        return []
    found = []

    def walk(node):
        if node.get("AXLabel") and node.get("type") in ("Button", "RadioButton", "CheckBox"):
            found.append(node)
        for child in node.get("children") or []:
            walk(child)

    for node in top:
        walk(node)
    return found


def tap(udid, label):
    u.run("axe", "tap", "--label", label, "--udid", udid, timeout=120)
    time.sleep(3)


def set_up(udid, case):
    """Goes through setup by the button that leads on, until Home's tabs are there."""
    seen = []
    for step in range(30):
        if u.tabs(udid):
            break
        buttons = {n["AXLabel"]: n for n in nodes(udid)}
        u.picture(udid, case / f"setup-{step:02}.png")
        pick = next((b for b in ["Don’t Allow"] + ONWARD if b in buttons), None)
        if not pick or seen[-2:] == [pick, pick]:
            # A question: answer it with its first choice, then lead on.
            choices = [k for k, n in buttons.items() if k not in ONWARD + ["Back", "Close", "Windows", "Use Apple Health", "Turn on access"] and n["frame"]["y"] > 80]
            if choices:
                tap(udid, choices[0])
                pick = next((b for b in ONWARD if b in {n["AXLabel"] for n in nodes(udid)}), pick)
        u.say(f"  - setup {step}: {list(buttons)[:6]} → {pick}")
        if not pick:
            if buttons:
                break
            time.sleep(5)
            # Apple's Screen Time prompt isn't in the tree: "Don't Allow" is pressed where it stands.
            if not nodes(udid):
                u.run("axe", "tap", "-x", "201", "-y", "820", "--udid", udid, timeout=120)
                time.sleep(4)
            continue
        seen.append(pick)
        tap(udid, pick)


def look(udid, case, name, when):
    u.picture(udid, case / f"{name}-{when}.png")
    found = u.tabs(udid)
    if found is None:
        u.say(f"- {when}: no tab bar in the tree; buttons {[n['AXLabel'] for n in nodes(udid)][:6]}")
    elif found[0] == "on":
        u.say(f"- {when}: tab bar on screen (bottom {found[1]} of {found[2]})")
    else:
        u.say(f"- {when}: **TAB BAR OFF SCREEN** (bottom {found[1]} of {found[2]})")


def moments(udid, case, name):
    u.sim("terminate", udid, u.BUNDLE)
    start = time.time()
    u.sim("launch", udid, u.BUNDLE)
    for at in (2, 10, 30):
        time.sleep(max(0, start + at - time.time()))
        look(udid, case, name, f"{at}s")
    for way in ("scroll-up", "scroll-down"):
        u.run("axe", "gesture", way, "--udid", udid, timeout=120)
        time.sleep(3)
        look(udid, case, name, way)
    u.sim("launch", udid, "com.apple.Preferences")
    time.sleep(4)
    u.sim("launch", udid, u.BUNDLE)
    time.sleep(5)
    look(udid, case, name, "back-from-another-app")


def case(build, app):
    name = f"{KIND}-{build}"
    where = u.OUT / name
    where.mkdir(parents=True, exist_ok=True)
    u.say(f"\n## {name}\n")
    udid = u.new_device()
    try:
        if KIND == "fresh":
            u.sim("install", udid, app, check=True)
            u.sim("launch", udid, u.BUNDLE)
            time.sleep(12)
            set_up(udid, where)
        else:
            u.sim("install", udid, u.OLD, check=True)
            files, keychain = u.earlier() if KIND == "v0.3.8" else u.samples(KIND)
            u.sim("launch", udid, u.BUNDLE)
            time.sleep(8)
            u.sim("terminate", udid, u.BUNDLE)
            data, group = u.containers(udid)
            for (place, file), body in files.items():
                folder = {"shared": group, "kept": group / "kept", "own": data / "Library/Application Support"}[place]
                folder.mkdir(parents=True, exist_ok=True)
                (folder / file).write_bytes(body)
            u.seeded_launch(udid, where, "old", keychain, [], "iphone-before")
            u.sim("install", udid, app, check=True)
        u.sim("launch", udid, u.BUNDLE)
        time.sleep(20)
        card = "OK" in [n["AXLabel"] for n in nodes(udid)]
        moments(udid, where, "first")
        if card:
            u.say("- there was a card; the same again once it's answered")
            said = lambda: (u.containers(udid)[1] / "kept/zone-said.json")
            u.say(f"- zone-said.json before OK: {said().read_text() if said().exists() else 'none'}")
            u.say(f"- zones.json: {(u.containers(udid)[1] / 'kept/zones.json').read_text()}")
            tap(udid, "OK")
            u.say(f"- zone-said.json after OK: {said().read_text() if said().exists() else 'none'}")
            look(udid, where, "ok", "right-after-ok")
            tap(udid, "OK")
            look(udid, where, "ok", "after-a-second-ok")
            moments(udid, where, "no-card")
    except Exception as error:
        u.say(f"- **the test itself stopped**: {type(error).__name__}: {str(error)[:300]}")
    finally:
        u.sim("shutdown", udid)
        u.sim("delete", udid)


u.OUT.mkdir(parents=True, exist_ok=True)
case("fixed", u.NEW)
(u.OUT / f"{KIND}.md").write_text("\n".join(u.REPORT) + "\n")
sys.exit(1 if any("TAB BAR OFF SCREEN" in l for l in u.REPORT[u.REPORT.index(f"\n## {KIND}-fixed\n"):]) else 0)
