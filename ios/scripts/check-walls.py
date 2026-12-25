#!/usr/bin/env python3
"""Fails if a part of the app loads or does something it must not (docs/architecture.md, "Parts and walls").

  ios/scripts/check-walls.py            the packages in ios/Packages
  ios/scripts/check-walls.py --test     plants one fault for each wall, and expects to catch it
"""
import re
import subprocess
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
    "Next": {"SwiftUI", "Foundation", "Promises", "StandIns", "Stage", "StageRules", "Words"},
    "Stage/StageRules": {"Foundation", "Promises", "Words", "Look"},
    "Stage/Stage": {"Foundation", "SwiftUI", "UIKit", "Promises", "StageRules", "Words", "Look"},
    "Look/Words": {"Foundation", "Promises"},
    "Look/Look": {"Foundation", "SwiftUI", "UIKit", "CoreText"},
    "Promises/StandIns": {"Foundation", "Promises", "Synchronization"},
}

# What the app people have today loads, and so everything in a release. A piece is added here on the day
# it's finished, so none slips in by being named in some Package.swift.
IN_THE_APP = {"TollCore", "TollData", "TollUI", "TollFeatures", "SleepModel"}

NETWORK = re.compile(r"\b(URLSession|URLRequest|NWConnection|NWPathMonitor|CFNetwork|CKContainer|CKDatabase|WKWebView)\b"
                     r"|\bimport\s+(FoundationNetworking|Network|CloudKit|WebKit|MultipeerConnectivity)\b"
                     )
FILES = re.compile(r"\bcontentsOf\w*:|\bFileManager\b|\bFileHandle\b|\bUserDefaults\b")
CLOCK = re.compile(r"\bDate\(\)|\bDate\.(?:now|init)\b|\btimeIntervalSinceNow\b|\bCalendar\.(current|autoupdatingCurrent)\b"
                   r"|\bTimeZone\.(current|autoupdatingCurrent)\b|\bLocale\.current\b|\.random\(|\.randomElement\(|\.shuffled\(|\bUUID\(\)"
                   r"|\bSystemRandomNumberGenerator\b")
# A color, a font or a movement, however it's written.
NAMED_COLOR = r"(?:red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown|white|black|gray|primary|secondary|accentColor)\b"
LOOK = re.compile(r"\bColor\b|\bUIColor\b|#colorLiteral\b|\.tint\(|\.font\(|\bFont\.|\bwithAnimation\b|\.animation\(|\.transition\("
                  r"|\bAnimation\b|\.(?:easeIn|easeOut|easeInOut|interpolatingSpring|interactiveSpring|snappy|bouncy)\b|\.(?:spring|linear)\("
                  r"|\b(?:phaseAnimator|keyframeAnimator|symbolEffect|contentTransition|matchedGeometryEffect)\b"
                  r"|\.foregroundStyle\(\.|\.(?:foregroundColor|background|fill|stroke|strokeBorder|shadow|border)\(\s*(?:color:\s*)?\." + NAMED_COLOR +
                  r"|\bRoundedRectangle\(")
APPROVE = re.compile(r"@_spi\(\s*SafetyCheck\s*\)")

# (what it catches, the pattern, who may do it)
WALLS = [
    ("talks to the network", NETWORK, {"PostOffice/PostOffice"}),
    ("approves a message", APPROVE, {"Promises/Promises", "Promises/StandIns", "Messages/SafetyCheck"}),
    # Saved files are read and written in one place, and a part's own pictures and tables in its own.
    ("reads a file or an address", FILES, {"SavedFiles/SavedFiles", "Windows/WindowEngine", "Look/Look"}),
    ("chooses a color, a font or a movement", LOOK, {"Look/Look", "Windows/WindowDrawing", "Stage/Stage"}),
    # Every rule is given the time and its dice, so a test can run any night. An adapter is told apart by
    # its target: it is the one that talks to iPhone.
    ("asks the clock or rolls dice", CLOCK, {"PostOffice/PostOffice", "Stage/Stage"}),
]
ADAPTER = re.compile(r"(Device|OnPhone)$")  # targets such as LockDevice may ask the clock


def code(text):
    """The code without comments and strings, so a sentence about a color isn't one. What a string has
    in \\( ) is code."""
    def bare(m):
        if m[0][0] != '"':
            return "\n" * m[0].count("\n")
        inside = " ".join(re.findall(r"\\\((.*?)(?=\\\(|$)", m[0], flags=re.S))
        return '""' + inside.replace('"', "") + "\n" * (m[0].count("\n") - inside.count("\n"))
    return re.sub(r'""".*?"""|"(?:\\.|[^"\\\n])*"|//[^\n]*|/\*.*?\*/', bare, text, flags=re.S)


def loaded():
    """The packages the app loads, as what-changed.sh follows them."""
    out = subprocess.run([str(ROOT.parents[1] / ".github/scripts/what-changed.sh"), "--loaded"],
                         capture_output=True, text=True, check=True, cwd=ROOT.parents[1]).stdout
    return set(out.split())


# The app's name is written in one place; a sentence takes it as a gap to fill.
NAME = re.compile(r"\bDusk\b")
NAME_PLACE = "Look/Sources/Words/AppName.swift"


def strings(text):
    """Each string in the code, with where it starts. Comments aren't sentences anyone is shown."""
    for m in re.finditer(r'//[^\n]*|/\*.*?\*/|#*""".*?"""#*|#*"(?:\\.|[^"\\\n])*"#*', text, re.S):
        if m[0][0] != "/":
            yield m.start(), m[0]


def faults(root):
    found = []
    for package in sorted(p for p in root.iterdir() if (p / "Package.swift").exists() and p.name not in OLD):
        for file in (package / "Sources").glob("*.swift"):
            found.append(f"{package.name}/Sources/{file.name}: put it in a target's folder")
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
                for m in re.finditer(r"(?:^|;)\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:public |internal |package |private )?import\s+(?:(?:struct|class|enum|func|protocol)\s+)?(\w+)", bare, re.M):
                    if m[1] not in may:
                        found.append(f"{where}: {target.name} may not import {m[1]}")
                for what, pattern, who in WALLS:
                    if name in who or (pattern is CLOCK and ADAPTER.search(target.name)):
                        continue
                    for m in pattern.finditer(bare):
                        line = bare.count("\n", 0, m.start()) + 1
                        found.append(f"{where}:{line}: {what} ({m[0].strip()})")
                named = [start for start, string in strings(text) for _ in NAME.finditer(string)]
                for start in named[1 if where == NAME_PLACE else 0:]:
                    line = text.count("\n", 0, start) + 1
                    found.append(f"{where}:{line}: spells the app's name, take it from AppName")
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
        "let v = view.tint(.orange)": "chooses a color",
        "let v = view.background(.black)": "chooses a color",
        "let a: Animation = .easeOut(duration: 1)": "chooses a color",
        "let v = view.symbolEffect(.pulse)": "chooses a color",
        'let s = "Pause Dusk"': "spells the app's name",
        'let s = """\n  Open Dusk.\n  """': "spells the app's name",
        "import Foundation; import SwiftUI": "may not import SwiftUI",
        'let s = "\\(Date())"': "asks the clock",
        "let d = Date(timeIntervalSinceNow: 0)": "asks the clock",
        "let make: () -> Date = Date.init": "asks the clock",
        "let d = try Data(contentsOf: url)": "reads a file or an address",
        "typealias Paint = Color": "chooses a color",
        "let v = x.tint(blue)": "chooses a color",
        "@_spi( SafetyCheck ) import Foundation": "approves a message",
    }
    fine = 'import Foundation\n// a note about Date(), Color.red and "Dusk"\nlet k = "duskStore"\nlet s = "import SwiftUI Date()"\nlet d = Date(timeIntervalSince1970: 0)\n'
    failed = 0
    for source, expected in [(fine, None), *planted.items()]:
        with tempfile.TemporaryDirectory() as folder:
            target = Path(folder) / "Promises/Sources" / "Promises"
            target.mkdir(parents=True)
            (target.parents[1] / "Package.swift").touch()
            (target / "A.swift").write_text(source + "\n")
            if "SafetyCheck" in source:  # Promises itself may, so another part tries
                (Path(folder) / "Promises").rename(Path(folder) / "Look")
                (Path(folder) / "Look/Sources/Promises").rename(Path(folder) / "Look/Sources/Look")
                MAY_IMPORT.setdefault("Look", {"Foundation"})
            got = faults(Path(folder))
            ok = got == [] if expected is None else any(expected in g for g in got)
            print("ok:" if ok else "FAILED:", expected or "ordinary code passes", "" if ok else got)
            failed += not ok
    with tempfile.TemporaryDirectory() as folder:
        target = Path(folder) / "Look/Sources/Words"
        target.mkdir(parents=True)
        (Path(folder) / "Look/Package.swift").touch()
        (target / "AppName.swift").write_text('let current = "Dusk"\n')
        ok = faults(Path(folder)) == []
        (target / "AppName.swift").write_text('let current = "Dusk"\nlet s = "Get Dusk"\n')
        ok = ok and any("spells the app's name" in g for g in faults(Path(folder)))
        print("ok:" if ok else "FAILED:", "the name in its one place, and only once")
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
    for package in sorted(loaded() - IN_THE_APP):
        problems.append(f"{package}: the app loads it, and it isn't on the list of finished parts")
    for problem in problems:
        print(f"::error::{problem}")
    print(f"{len(problems)} problems" if problems else "ok: every part keeps to its walls")
    sys.exit(1 if problems else 0)
