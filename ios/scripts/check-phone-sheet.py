#!/usr/bin/env python3
"""Refuses a store release while ios/scripts/phone-sheet.md has a row that's missing or out of date.

  ios/scripts/check-phone-sheet.py           fails and says which rows
  ios/scripts/check-phone-sheet.py --test    plants an empty, a failed and an out-of-date row

For the store release only: nothing that sends test builds runs it. Nothing cuts a store release yet,
so this script is that step: run it on the commit to be sent, and send it only if it passes. It needs
the tags, so fetch them.
"""
import datetime
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHEET = "ios/scripts/phone-sheet.md"
COLUMNS = ["id", "what to see", "piece", "covers", "who", "phone", "version", "date", "result"]


def rows(text):
    """Each row of the table as column name to what's written in it."""
    table = [[cell.strip() for cell in line.strip().strip("|").split("|")]
             for line in text.splitlines() if line.startswith("|")]
    if len(table) < 3 or table[0] != COLUMNS:
        raise ValueError(f"the table's columns must be: {', '.join(COLUMNS)}")
    for cells in table[2:]:
        if len(cells) != len(COLUMNS):
            raise ValueError(f"row {cells[0]!r} has {len(cells)} columns, not {len(COLUMNS)}")
        yield dict(zip(COLUMNS, cells))


def git(root, *args):
    return subprocess.run(["git", "-C", str(root), *args], capture_output=True, text=True)


def wrong(row, root):
    """Why a row doesn't allow a release, or nothing."""
    empty = [name for name in COLUMNS if not row[name]]
    if empty:
        return f"no {', '.join(empty)}"
    if row["result"].lower() != "pass":
        return f"result is {row['result']!r}"
    if not re.fullmatch(r"\d+\.\d+\.\d+", row["version"]):
        return f"version {row['version']!r} isn't like 1.2.3"
    try:
        datetime.date.fromisoformat(row["date"])
    except ValueError:
        return f"date {row['date']!r} isn't like 2027-01-31"
    tag = f"v{row['version']}"
    if git(root, "rev-parse", "-q", "--verify", f"refs/tags/{tag}").returncode:
        return f"there is no tag {tag}"
    covers = row["covers"].split()
    missing = [path for path in covers if not (root / path).exists()]
    if missing:
        return f"covers {', '.join(missing)}, which isn't there"
    # Tests don't run on a phone, and neither do these scripts.
    diff = git(root, "diff", "--quiet", tag, "HEAD", "--", *covers,
               ":(exclude)ios/scripts", ":(exclude,glob)ios/Packages/*/Tests/**")
    if diff.returncode:
        return f"{' '.join(covers)} changed since {tag}"
    return None


def check(root):
    try:
        found = list(rows((root / SHEET).read_text()))
    except (OSError, ValueError) as error:
        print(f"::error::{SHEET}: {error}")
        return 1
    bad = [(row["id"], why) for row in found if (why := wrong(row, root))]
    for name, why in bad:
        print(f"::error::phone sheet, {name}: {why}")
    if bad or not found:
        print(f"no release: {len(bad)} of {len(found)} rows stand in the way")
        return 1
    print(f"ok: all {len(found)} rows seen on this code")
    return 0


def test():
    failed = 0
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder)
        code = root / "ios/Packages/Lock/Sources/Lock.swift"
        sheet = root / SHEET
        for path in (code, sheet):
            path.parent.mkdir(parents=True, exist_ok=True)

        def commit():
            git(root, "add", "-A")
            git(root, "-c", "user.name=test", "-c", "user.email=test@example.com", "-c",
                "commit.gpgsign=false", "commit", "-qm", "x")

        def write(result="pass", who="tester"):
            sheet.write_text(f"| {' | '.join(COLUMNS)} |\n|{'-|' * len(COLUMNS)}\n"
                             f"| a | b | 4 | ios/Packages/Lock | {who} | p | 1.0.0 | 2027-01-31 | {result} |\n")

        def expect(code_wanted, what):
            nonlocal failed
            ok = check(root) == code_wanted
            print("ok:" if ok else "FAILED:", what)
            failed += not ok

        git(root, "init", "-q")
        code.write_text("one")
        commit()
        git(root, "tag", "v1.0.0")
        write()
        commit()
        expect(0, "a full sheet allows a release")
        write(who="")
        expect(1, "a missing row refuses")
        write(result="apps stayed locked")
        expect(1, "a row that didn't pass refuses")
        write()
        code.write_text("two")
        commit()
        expect(1, "a row older than the code it covers refuses")
    return failed


if __name__ == "__main__":
    sys.exit((1 if test() else 0) if "--test" in sys.argv else check(ROOT))
