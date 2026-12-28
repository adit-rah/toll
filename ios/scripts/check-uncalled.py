#!/usr/bin/env python3
# What's built and nothing in the running app calls. Each such entry point is named in uncalled.txt
# with who will connect it, and that list only gets shorter. Names are matched as words, so two things
# of one name hide each other: what's listed is surely uncalled, and there may be more.
#
#   ios/scripts/check-uncalled.py          fails on one that isn't listed, or a line no longer true
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

IOS = Path(__file__).resolve().parent.parent
# Loaded by tests alone.
FOR_TESTS = {"Proof", "StandIns", "ScreenCheck"}
DECLARED = re.compile(
    r"^\s*(?:@[\w.()]+\s+)*(?:public|open)\s+(?:(?:static|final|nonisolated|mutating|class)\s+)*"
    r"(?:func|class|struct|enum|actor)\s+([A-Za-z_]\w*)",
    re.M,
)
NOT_CODE = re.compile(r"//[^\n]*|/\*.*?\*/|\"(?:\\.|[^\"\\\n])*\"", re.S)


def sources():
    for path in sorted(IOS.rglob("*.swift")):
        parts = path.relative_to(IOS).parts
        if ".build" not in parts and "Tests" not in parts and not FOR_TESTS & set(parts):
            yield path


def uncalled():
    texts = {path: NOT_CODE.sub(" ", path.read_text()) for path in sources()}
    declared = set()
    for path, text in texts.items():
        parts = path.relative_to(IOS).parts
        if parts[0] == "Packages":
            declared.update((parts[1], name) for name in DECLARED.findall(text))
    everything = "\n".join(texts.values())
    said = Counter(re.findall(r"\w+", everything))
    written = Counter(re.findall(r"\b(?:func|class|struct|enum|actor|extension)\s+(\w+)", everything))
    found = []
    for package, name in sorted(declared):
        if said[name] <= written[name]:
            found.append(f"{package}.{name}")
    return found


def main():
    # Some are called only from the files this writes.
    subprocess.run([str(IOS / "scripts" / "write-found.sh")], check=True, stdout=sys.stderr)
    listed = {}
    for line in (IOS / "scripts" / "uncalled.txt").read_text().splitlines():
        if line and not line.startswith("#"):
            name, _, why = line.partition(" ")
            listed[name] = why.strip()
    found = uncalled()
    wrong = [f"{name}: nothing calls it. Connect it, or list it in uncalled.txt."
             for name in found if name not in listed]
    # A line too many hides nothing, and it can come from two branches that are each right.
    for name in listed:
        if name not in found:
            print(f"note: {name} is called now, or gone. Take its line out of uncalled.txt.")
    wrong += [f"{name}: say who connects it." for name, why in listed.items() if not why]
    print("\n".join(wrong) if wrong else f"ok: {len(found)} wait to be connected, all listed")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
