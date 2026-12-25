#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==12.0.0"]
# ///
"""Finds text that's cut short, on top of other text, or off the screen, in renders (docs/renders.md).

  ios/scripts/check-text.py [build/renders]    fails if it finds any
  ios/scripts/check-text.py --test             plants one fault of each kind, and expects to catch it

It reads ui.json and screen.png together: the tree says where each piece of text is, and the picture
says whether it ends in "…". Render at the largest text (variant ax5) on the smallest iPhone
(device "iPhone SE (3rd generation)") to see the worst case.
A card laid over other text is reported too: the tree can't say what's hidden, so look at the render.
"""
import json
import sys
import tempfile
from collections import Counter
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TEXT = {"StaticText", "Heading", "Button", "TextField", "CheckBox", "Link"}
# How far a frame may reach past the screen, or into another, before it counts. In points.
SLACK = 2
# How far a pixel must be from the background, out of 255, to be ink.
INK = 60


def words(node):
    return (node.get("AXLabel") or "").strip()


def holds_text(node):
    return any(c.get("type") in TEXT and words(c) or holds_text(c) for c in node.get("children") or [])


def texts(node, scroll=None, tabs=False):
    """Every innermost piece of text, with the scrolling area it moves with."""
    if node.get("type") == "ScrollArea":
        scroll = id(node)
    tabs = tabs or words(node) == "Tab Bar"
    frame = node.get("frame") or {}
    if (node.get("type") in TEXT and words(node) and not tabs and not holds_text(node)
            and frame.get("width", 0) > 4 and frame.get("height", 0) > 4):
        yield words(node), frame, scroll
    for child in node.get("children") or []:
        yield from texts(child, scroll, tabs)


def box(frame):
    return (frame["x"], frame["y"], frame["x"] + frame["width"], frame["y"] + frame["height"])


def off_screen(found, width, height):
    for label, frame, scroll in found:
        left, top, right, bottom = box(frame)
        # What scrolls may start above or below the screen. Nothing may start beside it.
        sideways = left < -SLACK or right > width + SLACK
        if sideways or (scroll is None and (top < -SLACK or bottom > height + SLACK)):
            yield f"off the screen: \"{label}\" at {tuple(round(v) for v in box(frame))}"


def described(a, b):
    """Whether one frame holds the other and is far bigger: words that describe a picture or a chart
    with text on it, not two pieces of text in each other's way. The same text listed twice too."""
    small, big = sorted((a, b), key=lambda r: (r[2] - r[0]) * (r[3] - r[1]))
    inside = (big[0] <= small[0] + SLACK and big[1] <= small[1] + SLACK
              and big[2] >= small[2] - SLACK and big[3] >= small[3] - SLACK)
    area = lambda r: (r[2] - r[0]) * (r[3] - r[1])
    return a == b or (inside and area(big) > 4 * area(small))


def overlapping(found):
    for n, (label, frame, scroll) in enumerate(found):
        for other, second, also in found[n + 1:]:
            a, b = box(frame), box(second)
            across = min(a[2], b[2]) - max(a[0], b[0])
            down = min(a[3], b[3]) - max(a[1], b[1])
            if scroll == also and across > SLACK and down > SLACK and not described(a, b):
                yield f"on top of each other: \"{label}\" and \"{other}\""


def shapes(mask):
    """The boxes of the separate marks in a black and white picture."""
    width, height = mask.size
    ink = bytearray(mask.tobytes())
    for start in range(len(ink)):
        if not ink[start]:
            continue
        ink[start] = 0
        stack, left, top, right, bottom = [start], width, height, 0, 0
        while stack:
            y, x = divmod(stack.pop(), width)
            left, top, right, bottom = min(left, x), min(top, y), max(right, x + 1), max(bottom, y + 1)
            for ny in range(max(0, y - 1), min(height, y + 2)):
                for nx in range(max(0, x - 1), min(width, x + 2)):
                    if ink[ny * width + nx]:
                        ink[ny * width + nx] = 0
                        stack.append(ny * width + nx)
        yield left, top, right, bottom


def ends_in_dots(picture):
    """Whether any line of text in the picture ends in three dots on its baseline: how iPhone marks
    text it has cut short."""
    grey = picture.convert("L")
    ground = Counter(grey.tobytes()).most_common(1)[0][0]
    marks = list(shapes(grey.point(lambda v: 255 if abs(v - ground) > INK else 0)))
    if not marks:
        return False
    tallest = max(b - t for _, t, _, b in marks)
    lines = []
    for mark in sorted((m for m in marks if m[3] - m[1] > 0.45 * tallest), key=lambda m: m[1]):
        line = next((l for l in lines if mark[1] < l["bottom"] and mark[3] > l["top"]), None)
        if line is None:
            lines.append(line := {"top": mark[1], "bottom": mark[3], "marks": []})
        line["top"], line["bottom"] = min(line["top"], mark[1]), max(line["bottom"], mark[3])
    for mark in marks:
        middle = (mark[1] + mark[3]) / 2
        for line in lines:
            if line["top"] - 2 <= middle <= line["bottom"] + 2:
                line["marks"].append(mark)
                break
    for line in lines:
        last = sorted(line["marks"], key=lambda m: m[2])[-3:]
        if len(last) < 3:
            continue
        high = line["bottom"] - line["top"]
        wide = [r - l for l, _, r, _ in last]
        tall = [b - t for _, t, _, b in last]
        middles = [(l + r) / 2 for l, _, r, _ in last]
        steps = [middles[1] - middles[0], middles[2] - middles[1]]
        bottoms = [m[3] for m in last]
        if (max(wide + tall) <= max(3, 0.3 * high) and max(wide + tall) - min(wide + tall) <= max(1, 0.12 * high)
                and max(bottoms) - min(bottoms) <= 1 and max(steps) - min(steps) <= max(1.5, 0.35 * min(steps))
                and max(steps) <= 0.6 * high
                # On the baseline: level with the foot of the other letters.
                and abs(bottoms[0] - Counter(m[3] for m in line["marks"]).most_common(1)[0][0]) <= max(2, 0.12 * high)):
            return True
    return False


def cut_short(found, screenshot, width):
    scale = screenshot.width / width
    for label, frame, _ in found:
        if label.endswith(("…", "...")):
            continue
        area = tuple(round(v * scale) for v in box(frame))
        area = (max(0, area[0]), max(0, area[1]), min(screenshot.width, area[2]), min(screenshot.height, area[3]))
        if area[2] - area[0] > 8 and area[3] - area[1] > 8 and ends_in_dots(screenshot.crop(area)):
            yield f"cut short: \"{label}\""


def faults(folder):
    """The faults of one rendered screen."""
    tree = json.loads((folder / "ui.json").read_text())
    roots = tree if isinstance(tree, list) else [tree]
    screen = roots[0]["frame"]
    found = [t for root in roots for t in texts(root)]
    screenshot = Image.open(folder / "screen.png").convert("RGB")
    return [
        *off_screen(found, screen["width"], screen["height"]),
        *overlapping(found),
        *cut_short(found, screenshot, screen["width"]),
    ]


def check(renders):
    # A motion render is caught mid-change, where things are meant to cross.
    screens = sorted(p.parent for p in renders.rglob("ui.json") if not p.parent.name.startswith("motion-"))
    if not screens:
        print(f"::error::no renders in {renders}")
        return 1
    count = 0
    for folder in screens:
        name = folder.relative_to(renders)
        try:
            found = faults(folder)
        except (OSError, ValueError, KeyError, IndexError) as error:
            found = [f"couldn't be read: {error}"]
        count += len(found)
        for fault in found:
            print(f"::error::{name}: {fault}")
    print(f"{count} problems in {len(screens)} screens" if count else f"ok: all text whole in {len(screens)} screens")
    return 1 if count else 0


def plant(folder, items, dots=False):
    """A made-up render: text blocks drawn as strokes, at 2 pixels a point."""
    picture = Image.new("RGB", (750, 1334), "white")
    draw = ImageDraw.Draw(picture)
    children = []
    for label, x, y, w, h in items:
        children.append({"type": "StaticText", "AXLabel": label, "frame": dict(x=x, y=y, width=w, height=h)})
        left, top = x * 2 + 4, y * 2 + 8
        for n in range(8):
            draw.rectangle([left + n * 16, top, left + n * 16 + 8, top + 24], fill="black")
        if dots:
            for n in range(3):
                draw.rectangle([left + 132 + n * 10, top + 20, left + 135 + n * 10, top + 24], fill="black")
    folder.mkdir(parents=True)
    picture.save(folder / "screen.png")
    screen = dict(x=0, y=0, width=375, height=667)
    (folder / "ui.json").write_text(json.dumps([{"type": "Application", "frame": screen, "children": children}]))


def test():
    fine = [("Apps lock at night", 16, 100, 300, 40), ("And open in the morning", 16, 160, 300, 40)]
    cases = [
        ("whole text passes", fine, False, None),
        ("cut short", fine[:1], True, "cut short"),
        ("on top of each other", [fine[0], ("Another line", 16, 120, 300, 40)], False, "on top of each other"),
        ("off the screen", [("Too far right", 300, 100, 200, 40)], False, "off the screen"),
    ]
    failed = 0
    for name, items, dots, expected in cases:
        with tempfile.TemporaryDirectory() as folder:
            plant(Path(folder) / "screen", items, dots)
            got = faults(Path(folder) / "screen")
            ok = got == [] if expected is None else any(g.startswith(expected) for g in got)
            print("ok:" if ok else "FAILED:", name, "" if ok else got)
            failed += not ok
    return failed


if __name__ == "__main__":
    if "--test" in sys.argv:
        sys.exit(1 if test() else 0)
    sys.exit(check(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build" / "renders"))
