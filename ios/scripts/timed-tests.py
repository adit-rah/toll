#!/usr/bin/env python3
# Which of a package's test suites run by themselves, as a `--filter` for `swift test`; nothing where
# none do. Beside hundreds of others a limit in real seconds is spent waiting for a turn. A suite is
# one of them if its file reads the real clock, sets a time limit or asks `isDoneAnyway`, which gives
# up after some minutes, or has a line "// Timed." where it waits some other way. A test folder with a
# file named .timed is one of them, whole.
#
#   ios/scripts/timed-tests.py <package folder>
import re
import sys
from pathlib import Path

TIMED = re.compile(r"ContinuousClock|SuspendingClock|\.timeLimit\(|\bisDoneAnyway \{|^// Timed\b", re.M)
# Types at the left edge: a nested one belongs to the suite around it.
TYPE = re.compile(r"^(?:@[^\n]*?\s)?(?:final\s+)?(?:struct|class|enum|actor|extension)\s+(\w+)", re.M)


def timed(package):
    folders, suites, lost = [], set(), []
    for folder in sorted(package.glob("Tests/*")):
        if (folder / ".timed").exists():
            folders.append(folder.name)
            continue
        for path in sorted(folder.rglob("*.swift")):
            text = path.read_text()
            if "@Test" not in text or not TIMED.search(text):
                continue
            names = TYPE.findall(text)
            if not names:
                lost.append(f"{path}: put its tests in a suite, so they can run by themselves.")
            suites.update(names)
    return folders, sorted(suites), lost


def main():
    folders, suites, lost = timed(Path(sys.argv[1]))
    if lost:
        sys.exit("\n".join(lost))
    parts = [rf"^{name}\." for name in folders]
    if suites:
        parts.append(rf"\.({'|'.join(suites)})(/|$)")
    print("|".join(parts))


if __name__ == "__main__":
    main()
