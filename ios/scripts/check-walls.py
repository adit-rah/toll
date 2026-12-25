#!/usr/bin/env python3
"""Fails if a part of the app loads or does something it must not (docs/architecture.md, "Parts and walls").

  ios/scripts/check-walls.py            the packages in ios/Packages
  ios/scripts/check-walls.py --test     plants one fault for each wall, and expects to catch it
"""
import re
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "ios" / "Packages"
# The app before the parts. They keep their own rules until the piece that replaces each one lands.
OLD = {"TollCore", "TollData", "TollUI", "TollFeatures", "SleepModel"}

# What each package's own code may import: "package/target" wins over "package". Tests aren't checked.
# A package missing from here fails, so a new part starts by saying what it may load.
MAY_IMPORT = {
    "Promises": {"Foundation"},
    "Next": {"SwiftUI", "Promises", "StandIns"},
    "Promises/StandIns": {"Foundation", "Promises", "Synchronization"},
}

NETWORK = re.compile(r"\b(URLSession|URLRequest|NWConnection|NWPathMonitor|CFNetwork|CKContainer|CKDatabase|WKWebView)\b"
                     r"|\bimport\s+(FoundationNetworking|Network|CloudKit|WebKit|MultipeerConnectivity)\b"
                     r"|\bcontentsOf:\s*URL\(string:")
CLOCK = re.compile(r"\bDate\(\)|\bDate\.now\b|\bCalendar\.(current|autoupdatingCurrent)\b"
                   r"|\bTimeZone\.(current|autoupdatingCurrent)\b|\bLocale\.current\b|\.random\(|\.randomElement\(|\.shuffled\(|\bUUID\(\)"
                   r"|\bSystemRandomNumberGenerator\b")
LOOK = re.compile(r"\bColor\(|\bColor\.[a-z]|\bUIColor\b|\.font\(|\bFont\.|\bwithAnimation\b|\.animation\(|\.transition\("
                  r"|\.foregroundStyle\(\.|\bRoundedRectangle\(")
APPROVE = re.compile(r"@_spi\(SafetyCheck\)")

# (what it catches, the pattern, who may do it)
WALLS = [
    ("talks to the network", NETWORK, {"PostOffice/PostOffice"}),
    ("approves a message", APPROVE, {"Promises/Promises", "Messages/SafetyCheck"}),
    ("chooses a color, a font or a movement", LOOK, {"Look/Look", "Windows/WindowDrawing", "Stage/Stage"}),
    # Every rule is given the time and its dice, so a test can run any night. An adapter is told apart by
    # its target: it is the one that talks to iPhone.
    ("asks the clock or rolls dice", CLOCK, {"PostOffice/PostOffice", "Stage/Stage"}),
]
ADAPTER = re.compile(r"(Device|OnPhone)$")  # targets such as LockDevice may ask the clock


def code(text):
    """The code without comments and strings, so a sentence about a color isn't one."""
    return re.sub(r'""".*?"""|"(?:\\.|[^"\\\n])*"|//[^\n]*|/\*.*?\*/',
                  lambda m: ('"' * 2 if m[0][0] == '"' else "") + "\n" * m[0].count("\n"), text, flags=re.S)


def faults(root):
    found = []
    for package in sorted(p for p in root.iterdir() if (p / "Package.swift").exists() and p.name not in OLD):
        for target in sorted(p for p in (package / "Sources").iterdir() if p.is_dir()):
            name = f"{package.name}/{target.name}"
            may = MAY_IMPORT.get(name, MAY_IMPORT.get(package.name))
            if may is None:
                found.append(f"{name}: say what it may import, in ios/scripts/check-walls.py")
                continue
            for file in sorted(target.rglob("*.swift")):
                text = file.read_text()
                bare = code(text)
                where = f"{package.name}/{file.relative_to(package)}"
                for m in re.finditer(r"^\s*(?:@\w+(?:\(\w+\))?\s+)*(?:public |internal |package |private )?import\s+(?:(?:struct|class|enum|func|protocol)\s+)?(\w+)", bare, re.M):
                    if m[1] not in may:
                        found.append(f"{where}: {target.name} may not import {m[1]}")
                for what, pattern, who in WALLS:
                    if name in who or (pattern is CLOCK and ADAPTER.search(target.name)):
                        continue
                    for m in pattern.finditer(bare):
                        line = bare.count("\n", 0, m.start()) + 1
                        found.append(f"{where}:{line}: {what} ({m[0].strip()})")
    return found


def test():
    planted = {
        "import SwiftUI": "may not import SwiftUI",
        "public import StandIns": "may not import StandIns",
        "@_spi(SafetyCheck) import Foundation": "approves a message",
        "let s = URLSession.shared": "talks to the network",
        "let now = Date()": "asks the clock",
        "let n = Int.random(in: 0..<3)": "rolls dice",
        "let c = Color.red": "chooses a color",
        "func f() { withAnimation { } }": "chooses a color",
        "import Foundation; import SwiftUI": "may not import SwiftUI",
        'let s = "\\(Date())"': "asks the clock",
        "let d = Date(timeIntervalSinceNow: 0)": "asks the clock",
        "let make: () -> Date = Date.init": "asks the clock",
        "let d = try Data(contentsOf: url)": "talks to the network",
        "@_spi( SafetyCheck ) import Foundation": "approves a message",
    }
    fine = 'import Foundation\n// a note about Date() and Color.red\nlet s = "import SwiftUI Date()"\nlet d = Date(timeIntervalSince1970: 0)\n'
    failed = 0
    for source, expected in [(fine, None), *planted.items()]:
        with tempfile.TemporaryDirectory() as folder:
            target = Path(folder) / "Promises/Sources" / ("StandIns" if "SafetyCheck" in source else "Promises")
            target.mkdir(parents=True)
            (target.parents[1] / "Package.swift").touch()
            (target / "A.swift").write_text(source + "\n")
            got = faults(Path(folder))
            ok = got == [] if expected is None else any(expected in g for g in got)
            print("ok:" if ok else "FAILED:", expected or "ordinary code passes", "" if ok else got)
            failed += not ok
    with tempfile.TemporaryDirectory() as folder:
        (Path(folder) / "New/Sources/New").mkdir(parents=True)
        (Path(folder) / "New/Package.swift").touch()
        ok = any("say what it may import" in g for g in faults(Path(folder)))
        print("ok:" if ok else "FAILED:", "a package nobody described")
        failed += not ok
    with tempfile.TemporaryDirectory() as folder:
        sources = Path(folder) / "Promises/Sources"
        sources.mkdir(parents=True)
        (sources.parent / "Package.swift").touch()
        (sources / "A.swift").write_text("import SwiftUI\n")
        ok = faults(Path(folder)) != []
        print("ok:" if ok else "FAILED:", "a file straight in Sources")
        failed += not ok
    return failed


if __name__ == "__main__":
    if "--test" in sys.argv:
        sys.exit(1 if test() else 0)
    problems = faults(ROOT)
    for problem in problems:
        print(f"::error::{problem}")
    print(f"{len(problems)} problems" if problems else "ok: every part keeps to its walls")
    sys.exit(1 if problems else 0)
