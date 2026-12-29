#!/usr/bin/env python3
"""Installs an earlier build, gives it data, installs main over it and says what changed.

usage: update.py <tag> <old.app> <new.app> <out> [damage …]   (damage: cut, empty, type)
"""
import base64, hashlib, json, os, pathlib, re, shutil, subprocess, sys, time

ROOT = pathlib.Path(__file__).resolve().parents[2]
BUNDLE, GROUP = "com.advan.toll", "group.com.advan.toll"
TAG, OLD, NEW = sys.argv[1], sys.argv[2], sys.argv[3]
OUT = pathlib.Path(sys.argv[4]).resolve()
DAMAGE = sys.argv[5:]
REPORT = []


def say(line):
    print(line, flush=True)
    REPORT.append(line)


def run(*args, check=False, env=None, timeout=300):
    done = subprocess.run(args, capture_output=True, text=True, timeout=timeout, env={**os.environ, **(env or {})})
    if check and done.returncode:
        raise SystemExit(f"{' '.join(args)}: {done.stderr}")
    return done.stdout.strip()


def sim(*args, **kw):
    return run("xcrun", "simctl", *args, **kw)


def new_device():
    data = json.loads(sim("list", "-j", "runtimes", "devicetypes"))
    runtime = max((r for r in data["runtimes"] if r["platform"] == "iOS" and r.get("isAvailable")),
                  key=lambda r: [int(p) for p in r["version"].split(".")])
    phones = [t for t in runtime["supportedDeviceTypes"] if re.fullmatch(r"iPhone \d+", t["name"])]
    phone = max(phones, key=lambda t: int(t["name"].split()[1]))
    udid = sim("create", "update", phone["identifier"], runtime["identifier"], check=True)
    boot(udid)
    time.sleep(60)
    return udid


def boot(udid):
    sim("boot", udid)
    sim("bootstatus", udid, "-b", timeout=600)


def tree(udid):
    # A busy simulator can leave the reader waiting; that's one empty look, not the end of the case.
    try:
        said = run("axe", "describe-ui", "--udid", udid, timeout=60)
    except subprocess.TimeoutExpired:
        return []
    try:
        nodes = json.loads(said)
    except ValueError:
        return []
    found = []

    def walk(node):
        if node.get("AXLabel") and node.get("type") != "Application":
            found.append(node["AXLabel"])
        for child in node.get("children") or []:
            walk(child)

    for node in nodes:
        walk(node)
    return found


def tabs(udid):
    """Nothing when the page has no tabs; else ("on" or "off", the tab's bottom, the screen's)."""
    try:
        nodes = json.loads(run("axe", "describe-ui", "--udid", udid, timeout=120))
    except (ValueError, subprocess.TimeoutExpired):
        return None
    found = []

    def walk(node):
        if node.get("AXLabel") == "Settings" and node.get("type") == "RadioButton":
            f = node["frame"]
            found.append(f["y"] + f["height"])
        for child in node.get("children") or []:
            walk(child)

    for node in nodes:
        walk(node)
    if not found:
        return None
    screen = nodes[0]["frame"]["height"]
    return ("on" if found[0] <= screen else "off", round(found[0]), round(screen))


def alive(udid):
    return any(line.split()[0].isdigit() and f"UIKitApplication:{BUNDLE}[" in line
               for line in sim("spawn", udid, "launchctl", "list").splitlines() if line.strip())


def picture(udid, path):
    sim("io", udid, "screenshot", str(path))
    run("sips", "--resampleWidth", "500", str(path))


def crashes(since):
    logs = pathlib.Path.home() / "Library/Logs/DiagnosticReports"
    return [p for p in logs.glob("Toll*") if p.stat().st_mtime > since]


def opening(udid, case, name):
    """One launch: seconds to a readable page, whether it's still running 9 s later, what it shows."""
    since = time.time()
    said = sim("launch", udid, BUNDLE)
    labels, took = [], None
    while time.time() - since < 60:
        labels = tree(udid)
        if labels and BUNDLE not in labels[0]:
            took = round(time.time() - since, 1)
            break
        time.sleep(0.3)
    time.sleep(9)
    running = alive(udid)
    picture(udid, case / f"{name}.png")
    (case / f"{name}.ui.json").write_text(run("axe", "describe-ui", "--udid", udid, timeout=120))
    labels = tree(udid)
    off = tabs(udid)
    if off and off[0] != "on":
        say(f"- **TAB BAR OFF SCREEN** at {name}: {off}")
    died = crashes(since)
    for p in died:
        shutil.copy(p, case)
    say(f"- {name}: {'first page ' + str(took) + ' s' if took else 'NOTHING TO READ in 60 s'}, "
        f"{'running' if running else 'NOT RUNNING'} after 9 s, {len(died)} crash reports. "
        f"Shows: {' | '.join(labels[:6])[:220]}")
    return labels


def containers(udid):
    data = pathlib.Path(sim("get_app_container", udid, BUNDLE, "data", check=True))
    group = sim("get_app_container", udid, BUNDLE, GROUP)
    if not group:
        say("- **no App Group in this build**: the simulator stand-in folder is used")
        return data, data / "Library/Application Support/simulator-group"
    return data, pathlib.Path(group)


def snapshot(udid, where):
    data, group = containers(udid)
    found = {}
    for label, root in (("group", group), ("app", data / "Library/Application Support"),
                        ("prefs", data / "Library/Preferences")):
        for p in sorted(root.rglob("*")) if root.is_dir() else []:
            if p.is_file() and "Library/Caches" not in str(p) and not p.name.startswith(".com.apple"):
                key = f"{label}/{p.relative_to(root)}"
                found[key] = p.read_bytes()
                copy = where / key
                copy.parent.mkdir(parents=True, exist_ok=True)
                copy.write_bytes(found[key])
    return found


def git(*args):
    return subprocess.run(["git", "-C", str(ROOT), *args], capture_output=True)


def samples(tag):
    """Every saved file as the newest sample of it at that tag shows it, and where it goes."""
    listing = (ROOT / "ios/Packages/SavedFiles/Sources/SavedFiles").glob("SavedList*.swift")
    text = "".join(p.read_text() for p in listing)
    places = dict(re.findall(r'SavedFile\(\s*"([^"]+)".*?\)\s*,\s*\.(\w+)', text, re.S))
    base = "ios/Packages/Start/Tests/KeptTests/Samples"
    names = git("ls-tree", "-r", "--name-only", tag, base).stdout.decode().split()
    newest = {}
    for path in names:
        parts = path[len(base) + 1:].split("/")
        if len(parts) == 2 and re.fullmatch(r"\d+(\.written)?\.json", parts[1]):
            key = (int(parts[1].split(".")[0]), "written" in parts[1])
            if parts[0] not in newest or key > newest[parts[0]][0]:
                newest[parts[0]] = (key, path)
    files, keychain = {}, []
    for name, (_, path) in newest.items():
        body = git("show", f"{tag}:{path}").stdout
        # Samples the repository says no version wrote; the one that version's code did write is used.
        if f"{name}/{newest[name][0][0]}" in ("plan.json/1", "lock.json/1") and not newest[name][0][1]:
            body = (ROOT / base / name / "1.written.json").read_bytes()
        if name.startswith(("window-", "post.")):
            keychain.append(["saved", name, base64.b64encode(body).decode()])
            continue
        # A note that everything was deleted, or a newer version's lock, would be another test.
        if name in ("erasing.json", "lock-beside.json", "waiting-lock-beside.json"):
            continue
        place = places.get(name.removeprefix("waiting-"), "kept")
        if place in ("shared", "kept"):
            files[(place, name)] = body
    return files, keychain


def earlier():
    """What v0.3.8 kept, from the samples of every past shape."""
    base = ROOT / "ios/Packages/SavedFiles/Tests/EarlierFilesTests/Samples"
    files = {("shared", "state.json"): (base / "v15.json").read_bytes(),
             ("shared", "nights.jsonl"): (base / "past.jsonl").read_bytes(),
             ("shared", "windows.json"): b"{}", ("shared", "model.json"): b"{}",
             ("own", "setup-draft.json"): b"{}"}
    year = b"dusk-nights 1 2026\n1109 0 - - - - - - - 1\n1110 1 630 1140 510 0 2 700 .\n"
    keychain = [[BUNDLE, "trialStart", base64.b64encode(b"2026-11-01T00:00:00Z").decode()],
                [BUNDLE, "nights.2026", base64.b64encode(year).decode()]]
    return files, keychain


def seeded_launch(udid, case, name, keychain, notify, out):
    data, _ = containers(udid)
    seed = case / f"{name}.seed.json"
    result = data / "tmp" / f"{name}.json"
    result.parent.mkdir(exist_ok=True)
    seed.write_text(json.dumps({"out": str(result), "keychain": keychain, "notify": notify}))
    sim("launch", udid, BUNDLE, env={"SIMCTL_CHILD_DYLD_INSERT_LIBRARIES": str(OUT.parent / "seed.dylib"),
                                      "SIMCTL_CHILD_SEED": str(seed)})
    for _ in range(40):
        time.sleep(0.7)
        if "Allow" in tree(udid):
            run("axe", "tap", "--label", "Allow", "--udid", udid)
        if result.exists():
            break
    time.sleep(6)
    sim("terminate", udid, BUNDLE)
    found = json.loads(result.read_text()) if result.exists() else {"pending": ["(not read)"], "keychain": []}
    (case / f"{out}.json").write_text(json.dumps(found, indent=1))
    return found


def leaves(value, path=""):
    if isinstance(value, dict) and value:
        for k, v in value.items():
            yield from leaves(v, f"{path}.{k}")
    elif isinstance(value, list) and value:
        for i, v in enumerate(value):
            yield from leaves(v, f"{path}[{i}]")
    else:
        yield path, value


def compare(before, after):
    say("\n| file | after the update |\n|---|---|")
    for name in sorted(set(before) | set(after)):
        old, new = before.get(name), after.get(name)
        if old == new:
            what = "same"
        elif old is None:
            what = f"new, {len(new)} bytes"
        elif new is None:
            what = "**GONE**"
        else:
            try:
                a, b = dict(leaves(json.loads(old))), dict(leaves(json.loads(new)))
                lost = [k for k in a if k not in b]
                changed = [f"{k}: {a[k]!r}→{b[k]!r}" for k in a if k in b and a[k] != b[k]]
                what = f"rewritten; lost {len(lost)} {lost[:6]}; changed {len(changed)} {changed[:4]}; added {len(b.keys() - a.keys())}"
            except ValueError:
                what = f"changed, {len(old)}→{len(new)} bytes"
        say(f"| {name} | {what[:420]} |")


def damaged(body, how):
    return {"cut": body[: len(body) // 2], "empty": b"", "type": b'["not", "what", "was", "there"]'}[how]


def case_for(how):
    name = f"{TAG}-{how or 'whole'}"
    case = OUT / name
    case.mkdir(parents=True, exist_ok=True)
    say(f"\n## {name}\n")
    udid = new_device()
    try:
        sim("install", udid, OLD, check=True)
        old_style = TAG == "v0.3.8"
        files, keychain = earlier() if old_style else samples(TAG)
        sim("launch", udid, BUNDLE)
        time.sleep(8)
        sim("terminate", udid, BUNDLE)
        data, group = containers(udid)
        for (place, file), body in files.items():
            folder = {"shared": group, "kept": group / "kept", "own": data / "Library/Application Support"}[place]
            folder.mkdir(parents=True, exist_ok=True)
            (folder / file).write_bytes(body)
        say(f"- seeded {len(files)} files and {len(keychain)} Keychain items")
        prefixes = ["headsUp-test", "dawn-test", "skips-test"] if old_style else ["test-old-reminder"]
        before_iphone = seeded_launch(udid, case, "old", keychain, prefixes, "iphone-before")
        opening(udid, case, "old-open")
        sim("terminate", udid, BUNDLE)
        if how:
            data, group = containers(udid)
            hurt = {}
            for p in [*group.glob("*.json"), *group.glob("*.jsonl"), *group.glob("kept/*.json")]:
                hurt[p] = damaged(p.read_bytes(), how)
                p.write_bytes(hurt[p])
            say(f"- damaged ({how}) {len(hurt)} files")
        before = snapshot(udid, case / "before")
        sim("install", udid, NEW, check=True)
        for n in (1, 2, 3):
            opening(udid, case, f"open-{n}")
            sim("terminate", udid, BUNDLE)
        if not how:
            sim("shutdown", udid)
            boot(udid)
            time.sleep(60)
            opening(udid, case, "open-after-restart")
            labels = tree(udid)
            if any(label.startswith("Settings") for label in labels):
                run("axe", "tap", "--label", "Settings", "--udid", udid)
                time.sleep(3)
                picture(udid, case / "settings.png")
                say(f"- Settings shows: {' | '.join(tree(udid)[:14])[:400]}")
            else:
                say(f"- no Settings on the first page; it has: {' | '.join(labels)[:400]}")
            sim("terminate", udid, BUNDLE)
        after = snapshot(udid, case / "after")
        compare(before, after)
        if how:
            kept = {hashlib.sha256(b).hexdigest() for b in after.values()}
            over = [n for n, b in before.items() if n.endswith((".json", ".jsonl")) and b
                    and hashlib.sha256(b).hexdigest() not in kept]
            say(f"\n- damaged files whose bytes are nowhere now: {over or 'none'}")
        now = seeded_launch(udid, case, "new", [], [], "iphone-after")
        say(f"- pending before: {before_iphone['pending']}\n- pending after: {now['pending']}")
        say(f"- Keychain before: {before_iphone['keychain']}\n- Keychain after: {now['keychain']}")
    except Exception as error:  # one case that breaks the test costs no other
        say(f"- **the test itself stopped**: {type(error).__name__}: {str(error)[:300]}")
    finally:
        sim("shutdown", udid)
        sim("delete", udid)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for how in ([] if os.environ.get("SKIP_WHOLE") else [None]) + DAMAGE:
        case_for(how)
    (OUT / f"{TAG}.md").write_text("\n".join(REPORT) + "\n")
    sys.exit(1 if any("TAB BAR OFF SCREEN" in line for line in REPORT) else 0)
