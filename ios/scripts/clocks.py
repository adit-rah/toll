"""Finds a clock (`TimelineView`) drawn inside another, for check-walls.py.

What a clock draws is followed by name, through views, functions and properties that draw, in every file.
A view handed over as a value, such as an `AnyView`, can't be followed."""
import re
from collections import namedtuple

Clock = namedtuple("Clock", "where schedule draws")
DECLARED = re.compile(r"\b(?:(struct|class|enum|actor|extension)\s+(?:\w+\.)*(\w+)|func\s+(\w+)|var\s+(\w+)\s*:)")


def closing(text, start):
    """Where the bracket that opens at `start` closes."""
    pairs, depth = {"(": ")", "{": "}", "[": "]"}, 0
    for at in range(start, len(text)):
        depth += (text[at] in pairs) - (text[at] in pairs.values())
        if depth == 0:
            return at
    return len(text) - 1


def body(text, start):
    """The block of what's declared at `start`: the first brace outside its brackets. None when it has none."""
    at = start
    while at < len(text):
        if text[at] in "([":
            at = closing(text, at)
        elif text[at] == "{":
            return at, closing(text, at)
        elif text[at] in "};=" or text[at] == "\n" and re.match(r"\s*(?:@|let\b|var\b|func\b|struct\b|private\b|case\b)", text[at:]):
            return None
        at += 1
    return None


def clocks_in(where, text):
    for m in re.finditer(r"\bTimelineView\s*\(", text):
        end = closing(text, m.end() - 1)
        block = re.compile(r"\s*\{").match(text, end + 1)
        draws = text[block.end() - 1:closing(text, block.end() - 1) + 1] if block else ""
        yield m.start(), Clock(f"{where}:{text.count(chr(10), 0, m.start()) + 1}", " ".join(text[m.end():end].split()), draws)


def nested(files):
    """Each (outer, inner) pair of clocks, from {path: the code without comments and strings}."""
    code, held = {}, {}  # what a view, or a part of one, is written as, and the clocks in that
    views = {m[1] for text in files.values() for m in re.finditer(r"\bstruct\s+(\w+)", text)}
    for where, text in files.items():
        written = list(clocks_in(where, text))
        for m in DECLARED.finditer(text):
            span = body(text, m.end())
            if not span:
                continue
            if m[2]:
                # What's put on every view (`extension View`) is a part, found by its own name.
                if m[2] not in views:
                    continue
                key = m[2]
            elif (m[3] or m[4]) != "body" and re.search(r"\bsome\s+View\b", text[m.end():span[0]]):
                key = (where, m[3] or m[4])
            else:
                continue
            code.setdefault(key, []).append((where, text[span[0]:span[1] + 1]))
            held.setdefault(key, set()).update(clock for at, clock in written if span[0] < at < span[1])
    parts = {}  # what's put on a view from any file
    for where, text in files.items():
        for m in re.finditer(r"\bextension\s+View\b", text):
            start, end = body(text, m.end()) or (0, 0)
            for name in re.findall(r"\bfunc\s+(\w+)", text[start:end]):
                if (where, name) in code:
                    parts.setdefault(name, set()).add((where, name))

    def draws(where, text):
        """The views made in some code, the parts of its own file's views it names, and what it puts on one."""
        found = {m[1] for m in re.finditer(r"(?<![.\w])(\w+)(?:<[^<>()]*>)?\s*[({]", text) if m[1] in code}
        found |= {(where, name) for name in re.findall(r"\b[a-z]\w*\b(?!\s*:)", text) if (where, name) in code}
        return found.union(*(parts.get(name, ()) for name in re.findall(r"\.(\w+)\s*[({]", text)))

    uses = {key: set().union(*(draws(*one) for one in ones)) - {key} for key, ones in code.items()}
    pairs = set()
    for where, text in files.items():
        written = list(clocks_in(where, text))
        for at, outer in written:
            seen, ahead = set(), draws(where, outer.draws)
            while ahead:
                key = ahead.pop()
                seen.add(key)
                ahead |= uses[key] - seen
            inside = set().union(*(held[key] for key in seen))
            opens = text.index(outer.draws, at) if outer.draws else 0
            inside |= {clock for spot, clock in written if opens < spot < opens + len(outer.draws)}
            pairs |= {(outer, inner) for inner in inside - {outer}}
    return sorted(pairs, key=lambda pair: (pair[0].where, pair[1].where))
