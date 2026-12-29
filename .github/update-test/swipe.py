#!/usr/bin/env python3
"""Which touches on a made-up Home open Windows.

usage: swipe.py <Toll.app> <out>
"""
import json, os, pathlib, subprocess, sys, time

APP, OUT = sys.argv[1], pathlib.Path(sys.argv[2])
UDID = os.environ["UDID"]
BUNDLE = "com.advan.toll"
OUT.mkdir(parents=True, exist_ok=True)


def run(*args, check=False):
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=120, check=check).stdout
    except subprocess.TimeoutExpired:
        return ""


def tree():
    found = []

    def walk(node):
        found.append(node)
        for child in node.get("children") or []:
            walk(child)

    try:
        for node in json.loads(run("axe", "describe-ui", "--udid", UDID)):
            walk(node)
    except ValueError:
        pass
    return found


def labels():
    return [n.get("AXLabel") for n in tree() if n.get("AXLabel")]


def where():
    seen = labels()
    if "Close" in seen and "Restore purchase" in seen:
        return "WINDOWS"
    return "home" if "Settings" in seen else "elsewhere " + str(seen[:4])


def fresh(scene):
    run("xcrun", "simctl", "terminate", UDID, BUNDLE)
    run("xcrun", "simctl", "launch", UDID, BUNDLE, "-TollDemo", scene)
    time.sleep(6)


def swipe(x0, y0, x1, y1, seconds):
    run("axe", "swipe", "--start-x", str(x0), "--start-y", str(y0), "--end-x", str(x1), "--end-y", str(y1),
        "--duration", str(seconds), "--udid", UDID, check=True)


# name, start y, and the move
STARTS = [("picture", 330), ("list", 620), ("low", 760), ("bottom-edge", 870)]
MOVES = [("flick up", 0, -250, 0.1), ("up", 0, -250, 0.5), ("slow up", 0, -250, 1.5),
         ("creep up", 0, -60, 2.0), ("down", 0, 200, 0.4), ("sideways", -150, 0, 0.3)]

run("xcrun", "simctl", "install", UDID, APP, check=True)
# Whether the button at the foot of each Home answers a tap, or the held sky lies over it.
for scene in ("new-page-tonight", "new-page-tonight+new"):
    fresh(scene)
    before = labels()
    run("axe", "tap", "-x", "201", "-y", "746", "--udid", UDID, check=True)
    time.sleep(4)
    after = labels()
    run("xcrun", "simctl", "io", UDID, "screenshot", str(OUT / f"{scene}-tapped-button.png"))
    print(f"- {scene}, tap on the foot button: {'changed to ' + str(after[:5]) if after != before else 'NOTHING HAPPENED'}", flush=True)
if sys.argv[3:] == ["button"]:
    sys.exit()
for scene in ("new-page-tonight", "new-page-tonight+new"):
    fresh(scene)
    print(f"## {scene}: {where()}", flush=True)
    for n in tree():
        if n.get("AXLabel"):
            f = n["frame"]
            print("  ", n.get("type"), repr(n["AXLabel"][:40]), [round(f[k]) for k in ("x", "y", "width", "height")])
    run("xcrun", "simctl", "io", UDID, "screenshot", str(OUT / f"{scene}.png"))
    # The control: a finger held still on the sky is meant to open Windows.
    for y in (330, 620):
        fresh(scene)
        run("axe", "touch", "-x", "200", "-y", str(y), "--down", "--up", "--delay", "1.0", "--udid", UDID, check=True)
        time.sleep(3)
        print(f"- hold 1 s at y={y}: {where()}", flush=True)
    fresh(scene)
    run("axe", "tap", "-x", "200", "-y", "330", "--udid", UDID, check=True)
    time.sleep(3)
    print(f"- tap at y=330: {where()}", flush=True)
    for start, y in STARTS:
        for move, dx, dy, seconds in MOVES:
            fresh(scene)
            swipe(200, y, 200 + dx, max(1, min(873, y + dy)), seconds)
            time.sleep(3)
            now = where()
            print(f"- {move} from {start}: {now}", flush=True)
            if now != "home":
                run("xcrun", "simctl", "io", UDID, "screenshot", str(OUT / f"{scene}-{start}-{move}.png".replace(" ", "-")))
for way in ("scroll-up", "scroll-down"):
    for again in range(3):
        fresh("new-page-tonight")
        run("axe", "gesture", way, "--udid", UDID)
        time.sleep(3)
        print(f"- gesture {way} #{again + 1}: {where()}", flush=True)
