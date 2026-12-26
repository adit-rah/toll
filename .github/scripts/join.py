#!/usr/bin/env python3
"""A git merge driver for the lists every part adds itself to: `join.py %O %A %B %P`.

Git calls a conflict wherever two branches add at the same place, and most here are only "my entry and
yours". This merges by words, not lines: what each side added is kept, and so is a change only one side
made. Two sides changing the same words, or a result that doesn't read right (brackets, something
declared twice), is left as an ordinary conflict for the branch's owner. It can't compile Swift: a train
does.
"""
import ast
import collections
import difflib
import os
import shutil
import re
import subprocess
import sys
import tempfile

TOKEN = re.compile(r'\s+|"""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"|(?://|#(?=\s))[^\n]*|\w+|.', re.S)
DECLARED = re.compile(r"^([ \t]*)(?:(?:public|private|internal|static|fileprivate)\s+)*(let|var|func|case|struct|enum)\s+(\S[^={\n]*)", re.M)
# A line that only names something, which twice over is once too many.
NAMES = re.compile(r'^\s*(?:\.package\(.*\),|\.product\(.*\),|import \w+|"[^"]*",)$')


def words(text):
    """The text as (space before, word) pairs, and the space at its end."""
    out, space = [], ""
    for found in TOKEN.findall(text):
        if found.isspace():
            space += found
        else:
            out.append((space, found))
            space = ""
    return out, space


def placed(pairs):
    """Each word with the brackets it's inside, each named by what stands before it: the "UIKit" of one
    set is then never taken for the "UIKit" of the next."""
    inside, out = [], []
    for i, (_, word) in enumerate(pairs):
        out.append((tuple(inside), word))
        if word in (")", "]", "}") and inside:
            inside.pop()
        if word in ("(", "[", "{"):
            inside.append(" ".join(w for _, w in pairs[max(0, i - 2) : i]) + word)
    return out


def opcodes(base, side):
    return difflib.SequenceMatcher(None, placed(base), placed(side), autojunk=False).get_opcodes()


def edits(base, side):
    return [(i1, i2, side[j1:j2]) for tag, i1, i2, j1, j2 in opcodes(base, side) if tag != "equal"]


def bare(chunk):
    return [w for _, w in chunk]


def both(ours, theirs):
    """Two additions at one place, ours first."""
    a, b = bare(ours), bare(theirs)
    # An addition at the very start of a file has no space before it.
    if not theirs[0][0] and ours[-1][1][-1:].isalnum() and theirs[0][1][:1].isalnum():
        theirs = [("\n", theirs[0][1])] + theirs[1:]
    if b[: len(a)] == a:
        return theirs
    if a[: len(b)] == b:
        return ours
    if a[-1] == "," and b[0] == ",":
        theirs = theirs[1:]
    # Two first entries of an empty list have no comma between them yet.
    elif a[-1] != "," and b[0] != "," and (a[-1].startswith('"') or a[-2:] == [".", "self"]):
        if b[0].startswith('"') or b[1:3] == [".", "self"]:
            ours = ours + [("", ",")]
            theirs = [(theirs[0][0] or " ", theirs[0][1])] + theirs[1:]
    return ours + theirs


def merge(base_text, ours_text, theirs_text):
    """The joined text, or None where the two sides changed the same words."""
    base, _ = words(base_text)
    ours, end = words(ours_text)
    theirs, _ = words(theirs_text)
    mine, yours = edits(base, ours), edits(base, theirs)
    for a1, a2, a in mine:
        for b1, b2, b in yours:
            adds = a1 == a2 and b1 == b2
            same = (a1, a2, bare(a)) == (b1, b2, bare(b))
            if not adds and not same and a1 <= b2 and b1 <= a2:
                return None
    theirs_only = {(i1, i2): chunk for i1, i2, chunk in yours}
    changes = []
    for i1, i2, chunk in mine:
        other = theirs_only.get((i1, i2))
        if other is not None and i1 == i2:
            del theirs_only[(i1, i2)]
            chunk = both(chunk, other)
        elif other is not None:
            del theirs_only[(i1, i2)]
        changes.append((i1, i2, chunk))
    changes += [(i1, i2, chunk) for (i1, i2), chunk in theirs_only.items()]
    # A word neither side touched is spaced as ours has it.
    spaced = dict(enumerate(base))
    for tag, i1, i2, j1, _ in opcodes(base, ours):
        if tag == "equal":
            spaced.update({i: ours[j1 + i - i1] for i in range(i1, i2)})
    out, at = [], 0
    for i1, i2, chunk in sorted(changes, key=lambda c: (c[0], c[1])):
        out += [spaced[i] for i in range(at, i1)] + chunk
        at = i2
    out += [spaced[i] for i in range(at, len(base))]
    return "".join(space + word for space, word in out) + end


def repeats(seq):
    """Where a run of 4 words or more is followed by itself: (start, length)."""
    for length in range(4, 60):
        same = 0
        for i in range(len(seq) - length):
            same = same + 1 if seq[i] == seq[i + length] else 0
            if same == length:
                yield i - length + 1, length


def undoubled(text, sides):
    """Without a stretch that both sides added and joining laid down twice, which neither side had."""
    had = set()
    for side in sides:
        seq = bare(words(side)[0])
        had |= {tuple(seq[i : i + n]) for i, n in repeats(seq)}
    while True:
        pairs, end = words(text)
        seq = bare(pairs)
        extra = next(((i, n) for i, n in repeats(seq) if tuple(seq[i : i + n]) not in had), None)
        if not extra:
            return text
        i, n = extra
        text = "".join(space + word for space, word in pairs[: i + n] + pairs[i + 2 * n :]) + end


def once(text, sides):
    """Without a naming line that joining has doubled."""
    allowed = {line: max(s.split("\n").count(line) for s in sides) for line in text.split("\n")}
    seen, kept = collections.Counter(), []
    for line in text.split("\n"):
        seen[line] += 1
        if not (NAMES.match(line) and seen[line] > max(allowed[line], 1)):
            kept.append(line)
    return "\n".join(kept)


def folded(text):
    """Two branches that each started the same top-level table: one table with both bodies."""
    table = re.compile(r"((?:^//[^\n]*\n)*)^(let (\w+)\b[^\n=]*= \[)\n(.*?)\n\]\n", re.M | re.S)
    while True:
        found = {}
        for m in table.finditer(text):
            if m[3] in found:
                first = found[m[3]]
                body = first[4].rstrip().rstrip(",") + ",\n" + m[4].rstrip().rstrip(",") + ","
                keys = re.findall(r'^  ("[^"]*"):', body, re.M)
                if len(keys) != len(set(keys)):
                    return text
                joined = f"{first[1]}{first[2]}\n{body}\n]\n"
                text = text[: first.start()] + joined + text[first.end() : m.start()] + text[m.end() :]
                break
            found[m[3]] = m
        else:
            return text


def twice(text):
    return collections.Counter((m[1], m[2], m[3].strip()) for m in DECLARED.finditer(text))


def keys(text):
    found = collections.Counter()
    for node in ast.walk(ast.parse(text)):
        if isinstance(node, ast.Dict):
            found.update(k.value for k in node.keys if isinstance(k, ast.Constant))
    return found


def nesting(text):
    kinds = collections.Counter(w for _, w in words(text)[0])
    return tuple(kinds[a] - kinds[b] for a, b in ("()", "[]", "{}"))


def wrong(path, text, ours, theirs):
    """Why the result can't be right, or nothing."""
    if nesting(text) != nesting(ours):
        return "brackets don't match"
    if path.endswith(".py"):
        try:
            found = keys(text)
        except SyntaxError:
            return "it isn't Python any more"
        if any(n > max(keys(ours)[k], keys(theirs)[k], 1) for k, n in found.items()):
            return "an entry is there twice"
    else:
        was = [twice(ours), twice(theirs)]
        for key, n in twice(text).items():
            # Cases of a switch and locals repeat; what sits at the top of a type or file doesn't.
            if len(key[0]) <= 2 and n > max(was[0][key], was[1][key], 1):
                return f"{key[2]} is declared twice"
    return ""


def parses(path, text):
    """False for Swift the compiler can't read: an entry cut in two can still have its brackets."""
    if not path.endswith(".swift") or not shutil.which("swiftc"):
        return True
    with tempfile.NamedTemporaryFile("w", suffix=".swift", encoding="utf-8") as file:
        file.write(text)
        file.flush()
        return subprocess.run(["swiftc", "-parse", file.name], capture_output=True).returncode == 0


def main(base_file, ours_file, theirs_file, path):
    base, ours, theirs = (open(f, encoding="utf-8").read() for f in (base_file, ours_file, theirs_file))
    text = merge(base, ours, theirs)
    why = "both sides changed the same words"
    if text is not None:
        text = once(undoubled(text, (ours, theirs)), (ours, theirs))
        if path.endswith("Package.swift"):
            text = folded(text)
        why = wrong(path, text, ours, theirs)
        if not why and parses(path, ours) and not parses(path, text):
            why = "joined, it isn't Swift any more"
    if not why:
        with open(ours_file, "w", encoding="utf-8") as out:
            out.write(text)
        if os.environ.get("JOINED"):
            with open(os.environ["JOINED"], "a") as log:
                print(path, file=log)
        return 0
    print(f"join: {path}: {why}", file=sys.stderr)
    subprocess.run(["git", "merge-file", "-L", "ours", "-L", "base", "-L", "theirs", ours_file, base_file, theirs_file])
    return 1


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:5]))
