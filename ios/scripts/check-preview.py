#!/usr/bin/env python3
"""Fails if the second app could share anything with today's, or today's could get its code
(docs/preview-app.md).

  ios/scripts/check-preview.py          this repository
  ios/scripts/check-preview.py --test   plants one fault for each rule, and expects to catch it
"""
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = "ios/Preview/Preview.xcodeproj/project.pbxproj"
TODAYS = "ios/Toll.xcodeproj/project.pbxproj"
# Packages of today's app. They name its app group, Keychain items and notifications.
TODAYS_PACKAGES = {"TollCore", "TollData", "TollUI", "TollFeatures", "SleepModel"}
# Today's ids: the app's, its extensions', its group and its purchases. The second app's own is allowed.
TODAYS_ID = re.compile(r"(?:group\.)?com\.advan\.toll(?!\.next\b)[\w.]*")
# What lets two apps of one team reach the same data, or be opened in each other's place.
SHARES = re.compile(r"application-groups|keychain-access-groups|icloud|ubiquity|CFBundleURLSchemes|family-controls")


def packages(root):
    out = subprocess.run([str(ROOT / ".github/scripts/what-changed.sh"), "--loaded", PROJECT],
                         capture_output=True, text=True, check=True, cwd=root).stdout
    return out.split()


def faults(root):
    found = []
    project = (root / PROJECT).read_text()
    config = (root / "ios/Preview/Preview.xcconfig").read_text()
    ids = re.findall(r"^PREVIEW_BUNDLE_ID\s*=\s*(\S+)", config, re.M)
    if ids != ["com.advan.toll.next"]:
        found.append(f"the second app's id must be com.advan.toll.next, not {ids}")
    used = set(re.findall(r'PRODUCT_BUNDLE_IDENTIFIER = "?([^";]+)', project))
    if used != {"$(PREVIEW_BUNDLE_ID)"}:
        found.append(f"the second app's project sets its own bundle id: {sorted(used)}")
    if "CODE_SIGN_ENTITLEMENTS" in project:
        found.append("the second app has no entitlement; its project names an entitlements file")
    loads = packages(root)
    for package in sorted(TODAYS_PACKAGES & set(loads)):
        found.append(f"the second app loads {package}, which is today's app")
    folders = [root / "ios/Preview", *(root / "ios/Packages" / p for p in loads)]
    for folder in folders:
        for file in sorted(folder.rglob("*")):
            relative = file.relative_to(folder)
            if not file.is_file() or {"Tests", ".build", ".swiftpm"} & set(relative.parts):
                continue
            if file.suffix not in {".swift", ".plist", ".entitlements", ".xcconfig", ".pbxproj"}:
                continue
            text = re.sub(r"//[^\n]*", "", file.read_text())
            where = file.relative_to(root)
            for m in TODAYS_ID.finditer(text):
                found.append(f"{where}: names today's id {m[0]}")
            for m in SHARES.finditer(text):
                found.append(f"{where}: {m[0]} would let it share with another app")
    todays = (root / TODAYS).read_text()
    for name in ("Preview", "Packages/Next", "com.advan.toll.next"):
        if re.search(rf"\b{re.escape(name)}\b", todays):
            found.append(f"today's project names {name}")
    for file in [root / "ios/Config/Base.xcconfig", *(root / "ios/Config").glob("*.entitlements")]:
        if "com.advan.toll.next" in file.read_text():
            found.append(f"{file.relative_to(root)}: today's app names the second app's id")
    return found


def test():
    def add(path, text):
        return lambda root: (root / path).open("a").write(text)

    def swap(path, old, new):
        return lambda root: (root / path).write_text((root / path).read_text().replace(old, new, 1))

    source = "ios/Preview/App/PreviewApp.swift"
    planted = [
        ("must be com.advan.toll.next", swap("ios/Preview/Preview.xcconfig", "toll.next", "toll")),
        ("sets its own bundle id", swap(PROJECT, '"$(PREVIEW_BUNDLE_ID)"', "com.advan.toll")),
        ("names an entitlements file", add(PROJECT, "CODE_SIGN_ENTITLEMENTS = x;\n")),
        ("loads TollCore", swap("ios/Packages/Next/Package.swift", 'path: "../Promises")',
                                'path: "../Promises"),\n    .package(path: "../TollCore")')),
        ("names today's id group.com.advan.toll", add(source, 'let g = "group.com.advan.toll"\n')),
        ("names today's id com.advan.toll.monthly", add(source, 'let m = "com.advan.toll.monthly"\n')),
        ("would let it share", add("ios/Preview/App/x.entitlements", "com.apple.security.application-groups\n")),
        ("today's project names Packages/Next", add(TODAYS, "relativePath = Packages/Next;\n")),
        ("today's project names Preview", add(TODAYS, "path = Preview;\n")),
        ("today's app names", add("ios/Config/Base.xcconfig", "X = com.advan.toll.next\n")),
    ]
    failed = 0
    for expected, plant in [(None, None), *planted]:
        with tempfile.TemporaryDirectory() as folder:
            copy = Path(folder)
            shutil.copytree(ROOT / "ios", copy / "ios", ignore=shutil.ignore_patterns(".build", ".swiftpm", "Tests"))
            if plant:
                (copy / "ios/Preview/App/x.entitlements").touch()
                plant(copy)
            got = faults(copy)
            ok = got == [] if expected is None else any(expected in g for g in got)
            print("ok:" if ok else "FAILED:", expected or "the repository as it is passes", "" if ok else got)
            failed += not ok
    return failed


if __name__ == "__main__":
    if "--test" in sys.argv:
        sys.exit(1 if test() else 0)
    problems = faults(ROOT)
    for problem in problems:
        print(f"::error::{problem}")
    print(f"{len(problems)} problems" if problems else "ok: the two apps share nothing")
    sys.exit(1 if problems else 0)
