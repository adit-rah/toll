#!/usr/bin/env python3
"""What only a real iPhone would show, caught from the code and from the built app.

No argument reads the sources. With the built app's folder, every button iPhone draws for us has to be
in what Xcode wrote down about the app: one that isn't does nothing when tapped.
"""
import json
import pathlib
import re
import sys

ios = pathlib.Path(__file__).resolve().parent.parent
INTENT = re.compile(r"\bstruct\s+(\w+)\s*:\s*[^{]*\b\w*Intent\b")
# The bare page, for a broken app, loads nothing of ours.
SHOWS = {"AppleSheet.swift", "PlainPhone.swift"}


def sources():
    for path in sorted(ios.rglob("*.swift")):
        parts = path.relative_to(ios).parts
        if "Tests" not in parts and ".build" not in parts:
            yield path, path.read_text()


def intents():
    return sorted({name for _, text in sources() for name in INTENT.findall(text)})


def check_sources():
    faults = []
    for path, text in sources():
        # The `async` form calls iPhone back off the main thread, which crashes on a tap.
        if re.search(r"didReceive\s+\w+\s*:\s*UNNotificationResponse\s*\)\s*async", text):
            faults.append(f"{path.relative_to(ios)}: hear a notification's tap in the form with "
                          "a completion handler, on the main actor")
        # One that doesn't come up, or answers twice, strands whoever asked.
        if path.name not in SHOWS and re.search(r"\.present\(\w", text):
            faults.append(f"{path.relative_to(ios)}: show Apple's sheets with AppleSheet")
    return faults


def check_built(app):
    listed = app / "Metadata.appintents" / "extract.actionsdata"
    if not listed.is_file():
        return [f"{listed} isn't there, so iPhone finds none of the app's buttons"]
    found = json.loads(listed.read_text()).get("actions", {})
    return [f"{name} isn't in the built app: include its package's AppIntentsPackage"
            for name in intents() if name not in found]


faults = check_built(pathlib.Path(sys.argv[1])) if len(sys.argv) > 1 else check_sources()
for fault in faults:
    print(f"::error::{fault}")
if not faults:
    print(f"ok: {len(intents())} buttons" if len(sys.argv) > 1 else "ok: nothing only a phone would show")
sys.exit(1 if faults else 0)
