#!/usr/bin/env python3
"""Tests join.py: what two sides added is kept, and nothing is guessed."""
import ast
import importlib.util
from pathlib import Path

spec = importlib.util.spec_from_file_location("join", Path(__file__).resolve().parent / "join.py")
join = importlib.util.module_from_spec(spec)
spec.loader.exec_module(join)


def joined(base, ours, theirs, path="a.swift"):
    text = join.merge(base, ours, theirs)
    if text is None:
        return None
    text = join.once(join.undoubled(text, (ours, theirs)), (ours, theirs))
    if path.endswith("Package.swift"):
        text = join.folded(text)
    return None if join.wrong(path, text, ours, theirs) else text


# A set over several lines, with the next entry after it: each addition stays in its own set.
base = 'M = {\n    "Next": {"A",\n             "K"},\n    "S": {"K"},\n}\n'
ours = 'M = {\n    "Next": {"A",\n             "K", "D"},\n    "Next/D": {"A", "K", "L"},\n    "S": {"K"},\n}\n'
theirs = 'M = {\n    "Next": {"A",\n             "K", "W", "V"},\n    "S": {"K"},\n    "W": {"A"},\n}\n'
got = ast.literal_eval(joined(base, ours, theirs, "c.py").split("=", 1)[1])
assert got == {"Next": {"A", "K", "D", "W", "V"}, "Next/D": {"A", "K", "L"}, "S": {"K"}, "W": {"A"}}, got
print("ok: entries that span lines are joined, each into its own set")

got = joined("let all: [T] = []\n", 'let all: [T] = ["a", "b"]\n', 'let all: [T] = [\n  "c",\n]\n')
assert got and all(w in got for w in ('"a", "b",', '"c",')), got
got = joined("import P\n\nlet x = 1\n", "import A\nimport P\n\nlet x = 1\n", "import B\nimport P\n\nlet x = 1\n")
assert got == "import A\nimport B\nimport P\n\nlet x = 1\n", got
print("ok: lists and imports keep both sides' entries")

assert joined("let n = 5\n", "let n = 6\n", "let n = 7\n") is None
assert joined("struct S {\n}\n", "struct S {\n  var a: Int { 1 }\n}\n", "struct S {\n  var a: Int { 2 }\n}\n") is None
assert joined("x = {\n}\n", 'x = {\n    "a": 1,\n}\n', 'x = {\n    "a": 2,\n}\n', "c.py") is None
print("ok: the same value changed, or the same name added twice, is left to the owner")

head = 'let pages = 1\n'
ours = head + 'let more: [String: [D]] = [\n  "Home": [a]\n]\n'
theirs = head + 'let more: [String: [D]] = [\n  "Plan": [b],\n]\n'
got = joined(head, ours, theirs, "Package.swift")
assert got and got.count("let more") == 1 and '"Home": [a]' in got and '"Plan": [b]' in got, got
print("ok: two branches that each started a table get one table")

got = joined('let features: [String] = ["A"]\n', 'let features: [String] = ["A", "B"]\n',
             'let features: [String] = ["A", "C"]\n', "Package.swift")
assert got == 'let features: [String] = ["A", "B", "C"]\n', got
assert join.wrong("Package.swift", "let f = 1\nlet f = 2\n", "let f = 1\n", "let f = 2\n")
print("ok: a list both added to is one list, and a name declared twice is refused")

import shutil
if shutil.which("swiftc"):
    assert join.parses("a.swift", "let a = [\n  b(c,\n    d)\n]\n") and not join.parses("a.swift", "let a = [b(c) d(e)]\n")
    print("ok: a result the compiler can't read is refused")
