#!/usr/bin/env python3
"""Fails if a part of the app loads or does something it must not (docs/architecture.md, "Parts and walls").

  ios/scripts/check-walls.py            the packages in ios/Packages
  ios/scripts/check-walls.py --test     plants one fault for each wall, and expects to catch it
"""
import plistlib
import re
import shutil
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import features

from clocks import nested

ROOT = Path(__file__).resolve().parents[2] / "ios" / "Packages"
# The sleep model keeps its own rules: the app doesn't load it.
OLD = {"SleepModel"}

# What each target may import is in its package's Walls file, one target a line, so a new part says it
# in a file of its own. A package without one fails.
def declared(root):
    """{"Package" or "Package/Target": what it may import}, from every Walls file."""
    may = {}
    for file in sorted(root.glob("*/Walls")):
        for line in file.read_text().splitlines():
            if line.strip() and not line.startswith("#"):
                target, _, names = line.partition(":")
                key = file.parent.name if target == "*" else f"{file.parent.name}/{target}"
                may[key] = set(names.split())
    return may


MAY_IMPORT = declared(ROOT)

NETWORK = re.compile(r"\b(URLSession|URLRequest|NWConnection|NWPathMonitor|CFNetwork|CKContainer|CKDatabase|WKWebView)\b"
                     r"|\bimport\s+(FoundationNetworking|Network|CloudKit|WebKit|MultipeerConnectivity)\b"
                     )
FILES = re.compile(r"\bcontentsOf\w*:|\.write\(\s*to(?:File)?:(?!\s*&)|\bFileManager\b|\bFileHandle\b|\bUserDefaults\b")
CLOCK = re.compile(r"\bDate\(\)|\bDate\.(?:now|init)\b|\btimeIntervalSinceNow\b|\bCalendar\.(current|autoupdatingCurrent)\b"
                   r"|\bTimeZone\.(current|autoupdatingCurrent)\b|\bLocale\.current\b|\.random\(|\.randomElement\(|\.shuffled\(|\bUUID\(\)"
                   r"|\bSystemRandomNumberGenerator\b")
# A color, a font or a movement, however it's written. A color by its bare name counts only where it's
# drawn, because a part may name a case of its own `.blue`.
HUES = r"\.(?:red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown|white|black|gray|primary|secondary|accentColor)\b"
DRAWS = (r"\.(?:overlay|foregroundStyle|foregroundColor|tint|background|listRowBackground|listRowSeparatorTint|listItemTint|colorMultiply"
         r"|fill|stroke|strokeBorder|shadow|border|containerBackground|accentColor|presentationBackground|toolbarBackground)\b")
LOOK = re.compile("|".join([
    r"\b(?:Color|UIColor|CGColor|CIColor|NSColor|UIFont|Animation|AnyTransition|UIViewPropertyAnimator|CADisplayLink|CATransaction)\b",
    r"\bCT?Font\w*\b|\bCA\w*Animation\b|\bFont\.|#colorLiteral\b|\bRoundedRectangle\(",
    r"\b\w*Gradient\b|\.(?:ultraThin|thin|regular|thick|ultraThick)Material\b|\bMaterial\.|\.glassEffect\b",
    DRAWS + r"\s*\([^()\n]*?(?:" + HUES + ")",
    r"\.foregroundStyle\(\.|\.tint\(",
    r"\.(?:font|fontWeight|fontDesign|fontWidth|bold|italic|kerning|tracking|lineSpacing|lineHeight)\(",
    r"\bwithAnimation\b|\.animation\b\s*[(,)]|\.animate(?:WithDuration)?\b\s*[({]|\.(?:transition|scrollTransition|navigationTransition|contentTransition)\b",
    r"\.(?:easeIn|easeOut|easeInOut|interpolatingSpring|interactiveSpring|snappy|bouncy)\b|\.(?:spring|linear)\(",
    r"\b(?:phaseAnimator|keyframeAnimator|symbolEffect|matchedGeometryEffect|PhaseAnimator|KeyframeAnimator)\b",
]))
# A gap or a corner written as a number where pages and widgets are drawn: Look's `Metrics` has them all, so a
# new look is made there. What one piece alone uses is a named value of its own. A share (`/ 2`) is none.
NUMBER = r"(?<![\w.$])(?<!/ )(?<!\* )(?!0\b(?!\.))\d"
SIZES = re.compile(r"\b(?:spacing|minLength|corner|cornerRadius): *[^,()\n]*?" + NUMBER
                   + r"|\.padding\((?:[^()]|\([^()]*\))*?" + NUMBER)
SIZED = {"Stage/Stage", "Widgets/WidgetViews"}
APPROVE = re.compile(r"@_spi\(\s*SafetyCheck\s*\)")

# The lock runs in extensions that load nothing else, so it keeps its own files, in one folder. Off iPhone
# its clock reads which boot this is from a file.
# Loading it is for the app and its extensions, which aren't checked here, and for the app's root. Naming
# it in the list above doesn't help another part.
THE_LOCK = {"Lock", "LockRules", "LockDevice", "LockInApp", "LockOnPhone"}
# One small target works out what the lock would do, over a book in memory. It has the lock's rules and no
# way to its files or to Screen Time.
RULES_ALONE = ("Start/LockMind", "LockRules")
LOCK_FILES = {"Lock/Sources/Lock/Files/", "Lock/Sources/LockOnPhone/SystemClock.swift",
              "Lock/Sources/LockDevice/SharedFolder.swift", "Lock/Sources/LockDevice/PhoneClock.swift"}

# What a page is made of (`Pages` in Promises) changes with every control on a page. These run beside the app,
# the lock among them, and load none of it, whatever their Walls say.
NO_PAGES = ("Lock", "PostOffice", "Widgets")

# (what it catches, the pattern, who may do it: a target, or a folder or file in one)
WALLS = [
    ("talks to the network", NETWORK, {"PostOffice/PostOffice"}),
    ("approves a message", APPROVE, {"Promises/Promises", "Promises/StandIns", "Messages/SafetyCheck"}),
    # Saved files are read and written in one place, and a part's own pictures and tables in its own.
    ("reads a file or an address", FILES, {"SavedFiles/SavedFiles", "SavedFiles/SavedFilesDevice", "Widgets/WidgetsDevice", "Windows/WindowEngine",
                                           # A shared picture or film, gone when the share sheet closes.
                                           "Windows/WindowsOnPhone",
                                           "Look/Look", "PlanEngine/PlanEngineDevice", *LOCK_FILES,
                                           "PhoneTest/PhoneTestSharedDevice", "PhoneTest/phone-test-answers",
                                           "Next/NextDevice", "Trouble/OpeningOnPhone"}),
    # `PlainPages` draws with iPhone's own type, for when ours may be what broke.
    # The last writes the engine's picture out as it came.
    ("chooses a color, a font or a movement", LOOK, {"Look/Look", "Windows/WindowDrawing", "Stage/Stage", "Widgets/WidgetViews", "Trouble/PlainPages",
                                                     "InvitePage/Sources/InvitePage/SVG.swift"}),
    # Every rule is given the time and its dice, so a test can run any night. An adapter is told apart by
    # its target: it is the one that talks to iPhone.
    ("asks the clock or rolls dice", CLOCK, {"PostOffice/PostOffice", "Shop/ShopStore", "Stage/Stage"}),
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


# The app's name is written in one place; a sentence takes it as a gap to fill. It's read from the
# build setting, so a rename moves this wall with it.
SETTINGS = ROOT.parent / "Config/Base.xcconfig"
NAME_PLACE = "Look/Sources/Words/AppName.swift"


def app_name(settings=SETTINGS):
    found = re.search(r"^APP_NAME[ \t]*=[ \t]*(.*?)[ \t]*(?://.*)?$", settings.read_text(), re.M)
    if not found or not found[1]:
        sys.exit(f"::error::no APP_NAME in {settings}")
    return found[1]


def spelled(name):
    """The name as code may type it, with either apostrophe."""
    parts = map(re.escape, re.split("['’]", name))
    return re.compile(r"(?<!\w)" + r"\\?['’]".join(parts) + r"(?!\w)")


def strings(text):
    """Each string in the code, with where it starts. Comments aren't sentences anyone is shown."""
    for m in re.finditer(r'//[^\n]*|/\*.*?\*/|#*""".*?"""#*|#*"(?:\\.|[^"\\\n])*"#*', text, re.S):
        if m[0][0] != "/":
            yield m.start(), m[0]


def faults(root, name_of_app=None):
    shown = spelled(name_of_app or app_name())
    found = features.faults(root)
    screens = features.parts(root)
    for package in sorted(p for p in root.iterdir() if (p / "Package.swift").exists() and p.name not in OLD):
        for file in (package / "Sources").glob("*.swift"):
            found.append(f"{package.name}/Sources/{file.name}: put it in a target's folder")
        if package.name in NO_PAGES and '"Pages"' in (package / "Package.swift").read_text():
            found.append(f"{package.name}/Package.swift: {package.name} may not load Pages")
        for target in sorted(p for p in (package / "Sources").iterdir() if p.is_dir()):
            name = f"{package.name}/{target.name}"
            # Before the list is asked, so a new package is covered without being named anywhere.
            for file in sorted(target.rglob("*.swift")):
                text = file.read_text()
                where = f"{package.name}/{file.relative_to(package)}"
                named = [start for start, string in strings(text) for _ in shown.finditer(string)]
                for start in named[1 if where == NAME_PLACE else 0:]:
                    line = text.count("\n", 0, start) + 1
                    found.append(f"{where}:{line}: spells the app's name, take it from AppName")
            may = MAY_IMPORT.get(name, MAY_IMPORT.get(package.name))
            if package.name == "Screens" and target.name[:-5] in screens:
                needs = [line[1] for line in screens[target.name[:-5]] if line[0] == "needs"]
                may = may | {n.split("/")[-1] for n in needs if "/" in n or n.endswith("Pages")}
            if may is None:
                found.append(f"{name}: say what it may import, in ios/Packages/{package.name}/Walls")
                continue
            for file in sorted(target.rglob("*.swift")):
                text = file.read_text()
                bare = code(text)
                where = f"{package.name}/{file.relative_to(package)}"
                for m in re.finditer(r"(?:^|;)\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:public |internal |package |private )?import\s+(?:(?:struct|class|enum|func|protocol)\s+)?(\w+)", bare, re.M):
                    if m[1] in THE_LOCK and package.name not in ("Lock", "AppRoot") and (name, m[1]) != RULES_ALONE:
                        found.append(f"{where}: only the app and its extensions load {m[1]}, a part uses Promises")
                    elif m[1] == "Pages" and package.name in NO_PAGES:
                        found.append(f"{where}: {package.name} may not load Pages")
                    elif m[1] not in may and not ("SCREENS" in may and m[1].endswith("Pages")):
                        found.append(f"{where}: {target.name} may not import {m[1]}")
                for what, pattern, who in WALLS:
                    if (name in who or where in who or any(w.endswith("/") and where.startswith(w) for w in who)
                            or (pattern is CLOCK and ADAPTER.search(target.name))):
                        continue
                    for m in pattern.finditer(bare):
                        line = bare.count("\n", 0, m.start()) + 1
                        found.append(f"{where}:{line}: {what} ({m[0].strip()})")
                if name in SIZED:
                    for m in SIZES.finditer(bare):
                        line = bare.count("\n", 0, m.end()) + 1
                        found.append(f"{where}:{line}: writes a gap or a corner as a number, take it from Metrics ({m[0].strip()})")
    return found


# What each extension may load. The monitor has about 6 MB, and a lock that iPhone kills locks nothing.
APPLE = {"Foundation", "DeviceActivity", "ManagedSettings", "ManagedSettingsUI", "UIKit"}
EXTENSIONS = {
    "Monitor": ("TollMonitor", {"LockDevice"}, APPLE - {"UIKit", "ManagedSettingsUI"}),
    "ShieldAction": ("TollShieldAction", {"LockDevice"}, APPLE - {"UIKit", "ManagedSettingsUI"} | {"Promises"}),
    "ShieldConfig": ("TollShieldConfig", {"LockDevice", "Words"}, APPLE | {"Promises"}),
}


DATES, DATES_WHY = "NSPrivacyAccessedAPICategoryFileTimestamp", "C617.1"


def says_dates(file):
    if not file.exists():
        return False
    said = plistlib.loads(file.read_bytes()).get("NSPrivacyAccessedAPITypes", [])
    return any(one.get("NSPrivacyAccessedAPIType") == DATES and DATES_WHY in one.get("NSPrivacyAccessedAPITypeReasons", [])
               for one in said)


def extension_faults(ios):
    """The code of each extension, and what the project links to it."""
    found = []
    project = (ios / "Toll.xcodeproj/project.pbxproj").read_text()
    for folder, (target, parts, apple) in EXTENSIONS.items():
        for file in sorted((ios / folder).rglob("*.swift")):
            for name in re.findall(r"^[ \t]*(?:@\w+(?:\([^)]*\))?[ \t]+)*(?:\w+[ \t]+)?import[ \t]+(?:(?:struct|class|enum|protocol|func|typealias|let|var)[ \t]+)?(\w+)", code(file.read_text()), re.M):
                if name not in parts | apple:
                    found.append(f"{folder}/{file.name}: {folder} may not import {name}")
        # The lock reads the date of its own files, which tells one book from the next. Apple wants that said by
        # every program that has the code.
        if "LockDevice" in parts and not says_dates(ios / folder / "PrivacyInfo.xcprivacy"):
            found.append(f"{folder}/PrivacyInfo.xcprivacy: {folder} loads the lock, so it has to say {DATES}, {DATES_WHY}")
        block = re.search(r"packageProductDependencies = \(([^)]*)\);\s*productName = " + target + ";", project)
        linked = set(re.findall(r"/\* (\w+) \*/", block[1])) if block else {"nothing that can be found"}
        if linked != parts:
            found.append(f"{target} links {', '.join(sorted(linked))}, and may link {', '.join(sorted(parts))}")
    for file in sorted((ios / "Widgets").rglob("*.swift")):
        if re.search(r"^[ \t]*(?:@\w+[ \t]+)*import[ \t]+(?:\w+[ \t]+)?Pages\b", code(file.read_text()), re.M):
            found.append(f"Widgets/{file.name}: the widget may not load Pages")
    return found


# A minute clock around Home's own minute clock kept v0.3.3 and v0.3.8 redrawing at their first screen, and
# nothing else got a turn. The same two alone in an empty app rest, so what else it takes isn't known, and every
# clock inside a clock is refused. A pair is listed here once its pages have been seen to rest on a simulator.
MAY_NEST = {("WindowView.swift", "Changes(", ".animation(")}


def clock_faults(ios):
    files = {str(file.relative_to(ios)): code(file.read_text()) for top in ("App", "Packages")
             for file in sorted((ios / top).rglob("*.swift")) if "Tests" not in file.relative_to(ios).parts}
    return [f"{inner.where}: a clock ({inner.schedule[:40]}) inside the one at {outer.where}, give the inner view the date"
            for outer, inner in nested(files)
            if not any(outer.where.split(":")[0].endswith(name) and inner.where.split(":")[0].endswith(name)
                       and outer.schedule.startswith(a) and inner.schedule.startswith(b) for name, a, b in MAY_NEST)]


# v0.3.3's first screen: Home kept its own minute, and then the window's palette got one around it.
STUCK = """
struct RootView: View {
  var body: some View {
    TimelineView(.everyMinute) { context in
      content.tollPalette(night: night(at: context.date), scheme: scheme)
    }
  }
  @ViewBuilder private var content: some View { live }
  private var live: some View { ZStack { if finished { LiveHome(model: model) } else { SetupFlow(app: model) } } }
}
struct LiveHome: View {
  var body: some View { DuskTabs(tab: $tab) { TimelineView(.everyMinute) { _ in HomeView(home: snapshot(model.now)) } } }
}
"""
# The same screen with one clock, and with two side by side.
RESTS = [STUCK.replace("""TimelineView(.everyMinute) { context in
      content.tollPalette(night: night(at: context.date), scheme: scheme)
    }""", "content"),
         "struct A: View { var body: some View { HStack { B(); C() } } }\n"
         "struct B: View { var body: some View { TimelineView(.everyMinute) { Text($0.date, style: .time) } } }\n"
         "struct C: View { var body: some View { TimelineView(.everyMinute) { Text($0.date, style: .time) } } }\n"]
# Out of sight: in a view put on another, in another file, and written straight inside.
HIDDEN = [("struct A: View { var body: some View { TimelineView(.everyMinute) { _ in Text(words).ticking() } } }",
           "extension View { func ticking() -> some View { overlay { TimelineView(.animation) { _ in Dot() } } } }"),
          ("struct A: View { var body: some View { TimelineView(.periodic(from: .now, by: 1)) { _ in B() } } }",
           "struct B: View { var body: some View { Group { C(size: 3) } } }\nstruct C: View { let size: Int\n var body: some View { TimelineView(.everyMinute) { _ in Dot() } } }"),
          ("struct A: View { var body: some View { TimelineView(.everyMinute) { _ in TimelineView(.animation) { _ in Dot() } } } }", "")]


# Each way of drawing that once got through.
STRAY = [
    "let g = LinearGradient(colors: [.red, .blue], startPoint: .top, endPoint: .bottom)",
    "let v = view.overlay(.red)",
    "let v = view.foregroundStyle(on ? .red : .blue)",
    "let v = view.listRowBackground(.red)",
    "let v = view.colorMultiply(.red)",
    "let v = view.background(.ultraThinMaterial)",
    "let c = CGColor(red: 1, green: 0, blue: 0, alpha: 1)",
    "let v = view.fontWeight(.bold)",
    "let v = view.fontDesign(.serif)",
    'let f = UIFont(name: "Courier", size: 12)',
    "UIView.animate(withDuration: 1) { }",
    "let a = CABasicAnimation()",
    "let v = TimelineView(.animation) { _ in }",
    "let v = view.scrollTransition { c, _ in c }",
    "let v = view.navigationTransition(.zoom)",
]
# Not drawing: a part's own cases, and Look's values handed on.
PLAIN = [
    "let frame: Frame = .blue",
    "let v = view.background(Colors.listPage.color).typeStyle(.title)",
    "let shows = frame == .white ? 1 : 0",
    "s.write(to: &out)",
]


def test():
    name = app_name()
    planted = {
        **{stray: "chooses a color" for stray in STRAY},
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
        f'let s = "Pause {name}"': "spells the app's name",
        f'let s = """\n  Open {name}.\n  """': "spells the app's name",
        "import Foundation; import SwiftUI": "may not import SwiftUI",
        'let s = "\\(Date())"': "asks the clock",
        "let d = Date(timeIntervalSinceNow: 0)": "asks the clock",
        "let make: () -> Date = Date.init": "asks the clock",
        "let d = try Data(contentsOf: url)": "reads a file or an address",
        "try data.write(to: url, options: .atomic)": "reads a file or an address",
        'try s.write(toFile: path, atomically: true, encoding: .utf8)': "reads a file or an address",
        "import Lock": "only the app and its extensions load Lock",
        "@testable import LockOnPhone": "only the app and its extensions load LockOnPhone",
        "import struct Lock.LockNight": "only the app and its extensions load Lock",
        "typealias Paint = Color": "chooses a color",
        "let v = x.tint(blue)": "chooses a color",
        "@_spi( SafetyCheck ) import Foundation": "approves a message",
    }
    fine = "\n".join(PLAIN) + f'\nimport Foundation\n// a note about Date(), Color.red and "{name}"\nlet k = "{name.lower()}Store"\nlet s = "import SwiftUI Date()"\nlet d = Date(timeIntervalSince1970: 0)\n'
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
    for path, source, allowed in [("Lock/Files/A.swift", "let m = FileManager.default", True),
                                  ("Lock/Engine/A.swift", "let m = FileManager.default", False),
                                  ("Lock/Files/A.swift", "let now = Date()", False),
                                  ("LockOnPhone/SystemClock.swift", "let now = Date()", True),
                                  ("LockDevice/SharedFolder.swift", "let m = FileManager.default", True),
                                  ("LockDevice/LockHere.swift", "let m = FileManager.default", False),
                                  ("LockRules/A.swift", "let now = Date()", False),
                                  ("LockOnPhone/A.swift", "let m = FileManager.default", False)]:
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / "Lock/Sources" / path
            file.parent.mkdir(parents=True)
            (Path(folder) / "Lock/Package.swift").touch()
            file.write_text(source + "\n")
            ok = (faults(Path(folder)) == []) == allowed
            print("ok:" if ok else "FAILED:", f"Lock's {path} {'may' if allowed else 'may not'}: {source}")
            failed += not ok
    # After a rename the new name is the one that can't be typed, apostrophe and all.
    for renamed, typed in [("Moonrise", "Moonrise"), ("Night's Watch", "Night’s Watch"), ("Night’s Watch", "Night\\'s Watch")]:
        with tempfile.TemporaryDirectory() as folder:
            settings = Path(folder) / "Base.xcconfig"
            settings.write_text(f"APP_NAME = {renamed}\n")
            target = Path(folder) / "Look/Sources/Words"
            target.mkdir(parents=True)
            (Path(folder) / "Look/Package.swift").touch()
            (target / "AppName.swift").write_text(f'let current = "{renamed}"\n')
            ok = faults(Path(folder), app_name(settings)) == []
            (target / "B.swift").write_text(f'let s = "Pause {typed}"\n')
            ok = ok and any("spells the app's name" in g for g in faults(Path(folder), app_name(settings)))
            (target / "B.swift").unlink()
            (target / "AppName.swift").write_text(f'let current = "{renamed}"\nlet s = "Get {renamed}"\n')
            ok = ok and any("spells the app's name" in g for g in faults(Path(folder), app_name(settings)))
            print("ok:" if ok else "FAILED:", f"a rename to {renamed}, typed as {typed}")
            failed += not ok
    for drawer in ("Windows/WindowDrawing", "Stage/Stage"):
        with tempfile.TemporaryDirectory() as folder:
            package, target = drawer.split("/")
            (Path(folder) / package / "Sources" / target).mkdir(parents=True)
            (Path(folder) / package / "Package.swift").touch()
            (Path(folder) / package / "Sources" / target / "A.swift").write_text("\n".join(STRAY) + "\n")
            MAY_IMPORT.setdefault(drawer, {"SwiftUI"})
            ok = not any("chooses a color" in g for g in faults(Path(folder)))
            print("ok:" if ok else "FAILED:", f"{drawer} may draw")
            failed += not ok
    for source, refused in [("VStack(spacing: 8) { }", True), ("x.padding(.top, 12 - cut(a, b))", True), ("x.padding(16)", True),
                            ("x.padding(on ? Metrics.Space.near : 4)", True), ("Outline(color: ink, corner: 10)", True),
                            ("VStack(spacing: 0) { }.padding(.top, on ? Metrics.margin : 0)", False),
                            ("x.padding(-(Metrics.tap - Self.tall) / 2).frame(width: 52)", False),
                            ("RoundedRectangle(cornerRadius: square ? 0 : height / 2)", False)]:
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "Stage/Sources/Stage").mkdir(parents=True)
            (Path(folder) / "Stage/Package.swift").touch()
            (Path(folder) / "Stage/Sources/Stage/A.swift").write_text(source + "\n")
            ok = any("as a number" in g for g in faults(Path(folder))) == refused
            print("ok:" if ok else "FAILED:", f"a size {'written out' if refused else 'by its name'}: {source}")
            failed += not ok
    with tempfile.TemporaryDirectory() as folder:
        (Path(folder) / "New/Sources/New").mkdir(parents=True)
        (Path(folder) / "New/Package.swift").touch()
        (Path(folder) / "New/Sources/New/A.swift").write_text(f'let s = "Open {name}"\n')
        got = faults(Path(folder))
        ok = any("say what it may import" in g for g in got) and any("spells the app's name" in g for g in got)
        print("ok:" if ok else "FAILED:", "a package nobody described")
        failed += not ok
    for package in NO_PAGES:
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / package / "Sources/A").mkdir(parents=True)
            manifest = Path(folder) / package / "Package.swift"
            manifest.touch()
            (Path(folder) / package / "Sources/A/A.swift").write_text("import Pages\n")
            MAY_IMPORT[f"{package}/A"] = {"Pages"}
            ok = any("may not load Pages" in g for g in faults(Path(folder)))
            (Path(folder) / package / "Sources/A/A.swift").write_text("")
            manifest.write_text('.product(name: "Pages", package: "Promises")\n')
            ok = ok and any("may not load Pages" in g for g in faults(Path(folder)))
            del MAY_IMPORT[f"{package}/A"]
            print("ok:" if ok else "FAILED:", f"{package} may not load Pages")
            failed += not ok
    here = ROOT.parent
    for change, expected in [(None, None), ("import", "Monitor may not import Next"), ("link", "TollMonitor links LockDevice, Next"),
                             ("dates", "Monitor/PrivacyInfo.xcprivacy: Monitor loads the lock")]:
        with tempfile.TemporaryDirectory() as folder:
            ios = Path(folder)
            for name in [*EXTENSIONS, "Toll.xcodeproj"]:
                shutil.copytree(here / name, ios / name)
            if change == "import":
                (ios / "Monitor/A.swift").write_text("import Next\n")
            if change == "link":
                project = ios / "Toll.xcodeproj/project.pbxproj"
                project.write_text(re.sub(r"(/\* LockDevice \*/,)(\s*\);\s*productName = TollMonitor;)", r"\1 X /* Next */,\2", project.read_text()))
            if change == "dates":
                said = ios / "Monitor/PrivacyInfo.xcprivacy"
                said.write_text(said.read_text().replace("C617.1", "3B52.1"))
            got = extension_faults(ios)
            ok = got == [] if expected is None else any(expected in g for g in got)
            print("ok:" if ok else "FAILED:", expected or "the extensions load only the lock", "" if ok else got)
            failed += not ok
    with tempfile.TemporaryDirectory() as folder:
        sources = Path(folder) / "Promises/Sources"
        sources.mkdir(parents=True)
        (sources.parent / "Package.swift").touch()
        (sources / "A.swift").write_text("import SwiftUI\n")
        ok = faults(Path(folder)) != []
        print("ok:" if ok else "FAILED:", "a file straight in Sources")
        failed += not ok
    for source, stuck in [((STUCK, ""), True), *(((rests, ""), False) for rests in RESTS), *((pair, True) for pair in HIDDEN)]:
        with tempfile.TemporaryDirectory() as folder:
            for file, text in zip(("App/A.swift", "Packages/B/Sources/B/B.swift"), source):
                (Path(folder) / file).parent.mkdir(parents=True)
                (Path(folder) / file).write_text(text)
            got = clock_faults(Path(folder))
            ok = bool(got) == stuck
            print("ok:" if ok else "FAILED:", "a clock inside a clock" if stuck else "clocks that aren't inside one another", "" if ok else got)
            failed += not ok
    return failed


if __name__ == "__main__":
    if "--test" in sys.argv:
        sys.exit(1 if test() else 0)
    problems = faults(ROOT) + extension_faults(ROOT.parent) + clock_faults(ROOT.parent)
    for problem in problems:
        print(f"::error::{problem}")
    print(f"{len(problems)} problems" if problems else "ok: every part keeps to its walls")
    sys.exit(1 if problems else 0)
