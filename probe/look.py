"""Opens clocks inside clocks, alone and in the app, and says which ones keep the main thread for good.

Every step has a time limit, and nothing goes on after a first launch that says nothing."""
import glob, os, pathlib, plistlib, re, shutil, subprocess, sys, tempfile, time

HERE = pathlib.Path(__file__).resolve().parent
W = pathlib.Path(tempfile.mkdtemp())
SHOTS = pathlib.Path("shots").resolve()
SHOTS.mkdir(exist_ok=True)
START = time.time()
DEADLINE = 540  # a piece has a Mac for 10 minutes at most


def do(*command, limit=60, must=False):
    """What it printed. None when it failed or took too long."""
    try:
        done = subprocess.run([str(c) for c in command], capture_output=True, text=True, timeout=limit)
    except subprocess.TimeoutExpired:
        print(f"  took over {limit} s: {' '.join(map(str, command))[:120]}", flush=True)
        done = None
    if done is not None and done.returncode == 0:
        return done.stdout
    if must:
        print(done.stdout[-1500:], done.stderr[-3000:]) if done else None
        sys.exit(f"stopped at: {' '.join(map(str, command))[:200]}")


def sim(*command, **more): return do("xcrun", "simctl", *command, **more)


def moves(name):
    first, second = SHOTS / f"{name}.png", W / "2.png"
    sim("io", UDID, "screenshot", first, limit=20); time.sleep(1.5); sim("io", UDID, "screenshot", second, limit=20)
    flat = []
    for n, png in enumerate((first, second)):
        do("sips", "-s", "format", "bmp", png, "--out", W / f"{n}.bmp", limit=20)
        flat.append((W / f"{n}.bmp").read_bytes() if (W / f"{n}.bmp").exists() else b"")
        (W / f"{n}.bmp").unlink(missing_ok=True)
    return f"; between two pictures {sum(a != b for a, b in zip(*flat))} of {len(flat[0])} bytes differ"


def run(name, app, *arguments, seconds, every=5, picture=False, opens=40):
    """One launch: the main thread's free moments and the CPU time, for each `every` seconds."""
    if time.time() - START + seconds + 25 > DEADLINE:
        return print(f"  {name}: no time left", flush=True)
    looks = round(seconds / every)
    said = pathlib.Path(app["data"]) / "tmp/probe.txt"
    said.unlink(missing_ok=True)
    launch = ("launch", "--terminate-running-process", UDID, app["id"], *arguments, "-every", every, "-looks", looks)
    pid = re.search(r": (\d+)", sim(*launch, limit=opens) or sim(*launch, limit=60) or "")
    if not pid:
        return print(f"  {name}: never launched", flush=True)
    began, more, used, text = time.time(), "", [], ""
    while time.time() - began < seconds + 8 and "end" not in text:
        time.sleep(0.2)
        text = said.read_text() if said.exists() else ""
        if pid and time.time() - began >= every * (len(used) + 1):
            used.append(cpu(pid[1]))
        if picture and not more and time.time() - began > 8:
            more = moves(name)
    sim("terminate", UDID, app["id"], limit=60)
    looked = [line for line in text.splitlines() if "beats" in line]
    print(f"  {name}{more}\n    " + ("\n    ".join(looked) if len(looked) < 4 else f"beats {[l.split(': ')[1].split(' beats')[0] for l in looked]}"
          + f"\n    outer clock {[int(re.search(r'outer (.d+)'.replace('.d', chr(92) + 'd'), l)[1]) for l in looked]}"
          + f"\n    inner clock {[int(re.search(r'inner (.d+)'.replace('.d', chr(92) + 'd'), l)[1]) for l in looked]}"
          + ("  reduced" if "reduced" in text else "")) + f"\n    cpu s in all {used}", flush=True)
    return bool(looked)


def cpu(pid):
    """Seconds of CPU the app has used so far."""
    said = (do("ps", "-o", "time=", "-p", pid, limit=10) or "").strip()
    return round(sum(float(part) * 60 ** at for at, part in enumerate(reversed(said.split(":")))), 2) if said else "gone"


def install(path):
    name = plistlib.loads((path / "Info.plist").read_bytes())["CFBundleIdentifier"]
    for part in [*glob.glob(f"{path}/Frameworks/*"), *glob.glob(f"{path}/PlugIns/*.appex"), path]:
        do("codesign", "--force", "--sign", "-", part)
    sim("uninstall", UDID, name)
    sim("install", UDID, path, limit=120, must=True)
    return {"id": name, "data": sim("get_app_container", UDID, name, "data", must=True).strip()}


def build(which):
    """The app with the counting clocks in it, packed for the pieces that open it."""
    folder = pathlib.Path(".").resolve()
    if which == "earlier":
        folder = W / "earlier"
        do("git", "worktree", "add", "-q", "--detach", folder, "v0.3.8", must=True)
    if subprocess.run([sys.executable, str(HERE / "patch.py"), which], cwd=folder, timeout=60).returncode:
        sys.exit("couldn't be patched")
    try:
        done = subprocess.run(["xcodebuild", "build", "-project", f"{folder}/ios/Toll.xcodeproj", "-scheme", "Toll", "-configuration", "Release",
                               "-destination", "generic/platform=iOS Simulator", "-derivedDataPath", str(W / "dd"), "-skipPackagePluginValidation",
                               "-skipMacroValidation", "ARCHS=arm64", "CODE_SIGNING_ALLOWED=NO", "COMPILER_INDEX_STORE_ENABLE=NO"],
                              capture_output=True, text=True, timeout=DEADLINE - 60)
    except subprocess.TimeoutExpired:
        sys.exit("the build took too long")
    if done.returncode:
        sys.exit("\n".join(sorted({l for l in (done.stdout + done.stderr).splitlines() if "error:" in l})[:12]))
    do("tar", "-C", W / "dd/Build/Products/Release-iphonesimulator", "-czf", "app.tar.gz", "Toll.app", must=True)
    print(f"built in {time.time() - START:.0f} s")


def pages(app):
    tonight, evening = ("-TollDemo", "new-page-tonight"), ("-lock", "10800")
    yield "tonight-rain", (*tonight, "-window", "rain", *evening), 90, False
    yield "tonight-sea", (*tonight, "-window", "sea", *evening), 90, False
    yield "tonight-roofs", (*tonight, "-window", "roofs", *evening), 60, False


def others(app):
    tonight, evening = ("-TollDemo", "new-page-tonight"), ("-lock", "10800")
    yield "tonight-sea-as-the-lock-comes", (*tonight, "-window", "sea", "-lock", "45"), 90, False
    yield "the-app-itself", ("-window", "rain", *evening), 30, False
    yield "tonight-roofs-last-minutes", (*tonight, "-window", "roofs", "-lock", "240"), 30, False
    yield "lock-page", ("-lockpage",), 20, False
    yield "lock-trial", ("-TollDemo", "new-lock"), 20, False
    yield "developers", ("-TollDemo", "new-developers"), 20, False
    yield "demo-parts", ("-TollDemo", "new-parts", "-window", "rain", *evening), 20, False
    yield "demo-home", ("-TollDemo", "new-home", "-window", "rain", *evening), 20, False
    yield "reduced-tonight-roofs", (*tonight, "-window", "roofs", *evening), 20, True


KINDS = ["minute", "now", "fixed", "steady", "frames"]


def pairs(app):
    """v0.3.8's own screen on saved files, with other clocks in place of its two."""
    do("git", "worktree", "add", "-q", "--detach", W / "earlier", "v0.3.8", must=True)
    do(sys.executable, HERE / "open-saved.py", W / "earlier", W / "saved", must=True)
    files = pathlib.Path(app["data"]) / "tmp/group.com.advan.toll"
    for outer, inner in [("fixed", "fixed"), ("minute", "now"), ("now", "minute"), ("fixed", "minute"), ("steady", "minute"), ("frames", "minute"),
                         ("minute", "fixed"), ("now", "now"), ("fixed", "now"), ("steady", "now"), ("frames", "now"), ("minute", "minute")]:
        files.mkdir(parents=True, exist_ok=True)
        for file in (W / "saved/recent-bought").iterdir():
            shutil.copy(file, files)
        yield f"{outer} > {inner}", ("-outer", outer, "-inner", inner), 10, False


def alone(app):
    for wrap, outer, inner in [("tabs", "none", "minute"), ("tabs", "minute", "minute"), ("tabs", "fixed", "fixed"), ("plain", "fixed", "fixed"),
                               ("plain", "minute", "minute"), ("tabs", "minute", "fixed"), ("tabs", "fixed", "minute"), ("tabs", "minute", "now"),
                               ("tabs", "now", "minute"), ("tabs", "now", "now"), ("tabs", "steady", "steady"), ("tabs", "steady", "frames"),
                               ("apart", "minute", "minute"), ("apart", "fixed", "fixed")]:
        yield f"{wrap}: {outer} > {inner}", ("-wrap", wrap, "-outer", outer, "-inner", inner), 10, False


def probe():
    app = W / "Toll.app"
    app.mkdir()
    (app / "Info.plist").write_bytes(plistlib.dumps({
        "CFBundleIdentifier": "com.example.probe", "CFBundleExecutable": "Probe", "CFBundleName": "Probe", "CFBundlePackageType": "APPL",
        "CFBundleVersion": "1", "CFBundleShortVersionString": "1", "MinimumOSVersion": "26.0", "UILaunchScreen": {}}))
    do("xcrun", "--sdk", "iphonesimulator", "swiftc", "-O", "-parse-as-library", "-target", "arm64-apple-ios26.0-simulator",
       HERE / "Probe.swift", HERE / "ProbeApp.swift", "-o", app / "Probe", limit=200, must=True)


def reduce(on):
    sim("spawn", UDID, "defaults", "write", "com.apple.Accessibility", "ReduceMotionEnabled", "-bool", "true" if on else "false")


what = sys.argv[1]
if what == "build":
    build(sys.argv[2])
    sys.exit()
if what == "alone":
    probe()
else:
    do("tar", "-xzf", "app.tar.gz", "-C", W, must=True)
# Booted once, here: the script would start a second boot behind this one, and the two collide.
UDID = (do("env", "BOOT=0", "ios/scripts/render-device.sh", limit=120, must=True)).strip().splitlines()[-1]
sim("bootstatus", UDID, "-b", limit=300, must=True)
sim("status_bar", UDID, "override", "--time", "9:41", "--batteryState", "charged", "--batteryLevel", "100")
app = install(W / "Toll.app")
print(f"ready at {time.time() - START:.0f} s", flush=True)
if not run("first", app, "-TollDemo", "new-page-tonight", seconds=10, opens=150):
    sys.exit("the first launch said nothing, so none would")
was = False
for name, arguments, seconds, reduced in {"pages": pages, "others": others, "pairs": pairs, "alone": alone}[what](app):
    if reduced != was:
        reduce(reduced)
        was = reduced
    run(name, app, *arguments, seconds=seconds, every=seconds / 2 if seconds <= 10 else 5, picture=what in ("pages", "others"))
print(f"done at {time.time() - START:.0f} s")
