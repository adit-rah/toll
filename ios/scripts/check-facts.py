#!/usr/bin/env python3
"""Every fact a page, message or part reads is written somewhere in the app.

A fact nobody writes is nil for ever: whatever reads it shows nothing, and nothing says why. So this
reads the Swift sources for each FactKey's id (two packages may declare one id) and fails on an id
that's read and never written. Tests, stand-ins and what releases don't load don't count.
`--test` checks the check.
"""

import collections
import pathlib
import re
import sys

IOS = pathlib.Path(__file__).resolve().parent.parent

# Packages and targets whose writes never reach a release.
NOT_THE_APP = {"TryPages", "Proof", "Next", "StandIns", "Tests"}

# Read, and not written yet. Take a line out once something writes it: the check says when.
EXCEPTIONS = {
    "coffee.late": "waits on words about health",
    "naps": "waits on words about health",
    "weekends.theirs": "nothing asks it yet",
    "nights.known": "nothing counts the nights yet",
    "recent.ranLater": "nothing counts the nights yet",
    "lock.leaveOpen": "the lock doesn't say which app",
    "plan.fewerNights": "the plan doesn't ask it yet",
    "plan.offerSaid": "the offer's own words aren't built",
}

# What takes a key and reads the fact under it.
READS = r"\b(?:value|fact|known|steady|from|times)\(\s*(?:\.\w+\s*,\s*)?"


def uses(sources):
    """The ids declared, those read and those written, each with the files that do it."""
    sources = {path: re.sub(r"//[^\n]*", "", text) for path, text in sources.items()}
    names, aliases = collections.defaultdict(set), collections.defaultdict(set)
    for path, text in sources.items():
        for block in re.finditer(r"extension FactKey\b[^{]*\{(.*?)^\}", text, re.S | re.M):
            for name, key in re.findall(
                r'static var (\w+): Self \{\s*\.init\("([^"]+)"\)\s*\}', block[1]
            ):
                names[key].add(name)
        for name, key in re.findall(r'(?:let|var) (\w+) = FactKey<[^()]*>\("([^"]+)"\)', text):
            aliases[key].add((path, name))
        for key in re.findall(r'FactKey<[^()]*>\("([^"]+)"\)', text):
            names[key]
    read, written = collections.defaultdict(set), collections.defaultdict(set)
    for key in names:
        for path, text in sources.items():
            forms = [r'FactKey(?:<[^()]*>)?\("%s"\)' % re.escape(key)]
            forms += [r"(?:FactKey(?:<[^()]*?>)?)?\.%s\b" % name for name in names[key]]
            forms += [r"(?:Self\.|\b)%s\b" % name for at, name in aliases[key] if at == path]
            ref = "(?:%s)" % "|".join(forms)
            subscript = r"\b\w*[fF]acts\??\[\s*" + ref + r"\s*\]"
            if re.search(subscript + r"\s*=(?!=)", text) or re.search(r"\bput\(\s*" + ref, text):
                written[key].add(path)
            if re.search(subscript + r"(?!\s*=(?!=))", text) or re.search(READS + ref, text):
                read[key].add(path)
    return set(names), read, written


def problems(sources, exceptions):
    keys, read, written = uses(sources)
    said = []
    for key in sorted(keys):
        if key in read and key not in written and key not in exceptions:
            said.append(f"{key} is read and nobody writes it: {', '.join(sorted(read[key]))}")
        if key not in read and key not in written:
            said.append(f"{key} is declared, and this check sees no read or write of it")
    for key in sorted(exceptions):
        if key in written:
            said.append(f"{key} is written now: take it out of the exceptions")
        elif key not in read:
            said.append(f"{key} is read nowhere: take it out of the exceptions")
    return said


def app_sources():
    found = {}
    for path in IOS.rglob("*.swift"):
        parts = path.relative_to(IOS).parts
        if NOT_THE_APP & set(parts) or any(part.startswith(".") for part in parts):
            continue
        found[str(path.relative_to(IOS))] = path.read_text()
    return found


def check_the_check():
    keys = 'extension FactKey where Value == Bool {\n  static var a: Self { .init("x.a") }\n}\n'
    cases = [
        ("if facts.value(.a, at: now) == true {}", {}, "x.a is read and nobody"),
        ("if snapshot.facts[.a] == nil {}", {}, "x.a is read and nobody"),
        ("context.fact(.a)\n// facts[.a] = Fact(true)", {}, "x.a is read and nobody"),
        ("own[.a] = true\nfacts.value(.a, at: now)", {}, "x.a is read and nobody"),
        ('facts.value(FactKey<Bool>("x.b"), at: now)\nfacts[.a] = f', {}, "x.b is read"),
        ("facts.value(.a, at: now)\nsnapshot.facts[.a] = f", {}, None),
        ("facts.value(.a, at: now)", {"x.a": "why"}, None),
        ("facts.value(.a, at: now)\nfacts[.a] = f", {"x.a": "why"}, "x.a is written now"),
        ("", {}, "sees no read or write"),
    ]
    for text, exceptions, expected in cases:
        said = problems({"Keys.swift": keys, "Use.swift": text}, exceptions)
        right = not said if expected is None else any(expected in line for line in said)
        if not right:
            sys.exit(f"check-facts is wrong about {text!r}: {said}")
    print("check-facts: the check holds")


def main():
    if "--test" in sys.argv:
        return check_the_check()
    sources = app_sources()
    keys, read, written = uses(sources)
    # Finding next to nothing would pass for the wrong reason.
    if len(keys) < 60:
        sys.exit(f"check-facts found only {len(keys)} facts: it's looking in the wrong place")
    said = problems(sources, EXCEPTIONS)
    if said:
        sys.exit("\n".join(said))
    unread = sorted(set(written) - set(read))
    print(f"check-facts: {len(keys)} facts, every one read is written. Never read: {unread}")


if __name__ == "__main__":
    main()
