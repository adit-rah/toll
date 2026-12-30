#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==12.0.0"]
# ///
"""Puts renders (docs/renders.md) beside pictures of how they should look, with a difference score.

  ios/scripts/compare-renders.py --references DIR     against pictures in a folder of yours
  ios/scripts/compare-renders.py --approved           against the approved renders; fails on a change
  ios/scripts/compare-renders.py --approve [NAME...]  keep these renders (or all) as approved, and push
  ios/scripts/compare-renders.py --test               plants a change, and expects to catch it
  --renders DIR  default build/renders      --out DIR  default build/compare

A reference is matched to a render by name: a scenario called new-page-tonight looks for new-page-tonight.png or .jpg
anywhere under DIR. A file DIR/map.txt with lines "scenario path/in/dir.jpg" names others. The score is
the percent of pixels that visibly differ, leaving out iPhone's status bar and home bar.

The approved renders are one commit on the branch pictures/approved, replaced on every approval, so
the repository holds one small copy and no history of them. Run no other git command on that branch.
Approve only after looking at the sheet. Only renders go there, never a reference.
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
BRANCH = "pictures/approved"
# Every picture is brought to this many pixels wide: enough to see a moved word, small enough to store.
WIDE = 390
# A pixel differs when one of its colors is this far off, out of 255: more than anti-aliasing moves it.
FAR = 32
# A render that differs from its approved picture by more than this percent has changed.
CHANGED = 0.1
# Parts of the height that iPhone draws: the status bar at the top and the home bar at the bottom.
TOP, BOTTOM = 0.065, 0.025


def fit(picture):
    picture = picture.convert("RGB")
    return picture.resize((WIDE, round(picture.height * WIDE / picture.width)), Image.LANCZOS)


def compare(expected, render):
    """The percent of pixels that differ, and a picture of where, in red over the render."""
    a, b = fit(expected), fit(render)
    height = max(a.height, b.height)
    first, last = round(height * TOP), round(height * (1 - BOTTOM))
    canvases = []
    for picture in (a, b):
        canvas = Image.new("RGB", (WIDE, height), (255, 0, 255))
        canvas.paste(picture, (0, 0))
        canvases.append(canvas.filter(ImageFilter.GaussianBlur(0.6)))
    r, g, blue = ImageChops.difference(*canvases).split()
    worst = ImageChops.lighter(ImageChops.lighter(r, g), blue)
    mask = worst.point(lambda v: 255 if v > FAR else 0)
    ImageDraw.Draw(mask).rectangle([0, 0, WIDE, first - 1], fill=0)
    ImageDraw.Draw(mask).rectangle([0, last, WIDE, height], fill=0)
    score = 100 * mask.histogram()[255] / (WIDE * (last - first))
    faded = Image.blend(fit(render).convert("L").convert("RGB"), Image.new("RGB", b.size, "white"), 0.6)
    where = Image.new("RGB", (WIDE, height), "white")
    where.paste(faded, (0, 0))
    where.paste((220, 0, 0), (0, 0), mask)
    return score, where


def sheet(rows, out):
    """One picture: a line for each screen, the worst first. Expected, render, difference."""
    rows = sorted(rows, key=lambda row: -row[1])
    font = ImageFont.load_default(size=22)
    gap, head = 16, 40
    heights = [max(fit(e).height, fit(r).height) + head for _, _, e, r, _ in rows]
    page = Image.new("RGB", (3 * WIDE + 4 * gap, sum(heights) + gap * (len(rows) + 1)), (128, 128, 128))
    draw = ImageDraw.Draw(page)
    top = gap
    for (name, score, expected, render, where), height in zip(rows, heights):
        draw.text((gap, top + 6), f"{name}: {score:.2f}% differs", font=font, fill="white")
        for column, picture in enumerate((fit(expected), fit(render), where)):
            page.paste(picture, (gap + column * (WIDE + gap), top + head))
        top += height + gap
    out.mkdir(parents=True, exist_ok=True)
    page.save(out / "sheet.png")
    text = "".join(f"{score:6.2f}  {name}\n" for name, score, *_ in rows)
    (out / "scores.txt").write_text(text)
    print(text + str(out / "sheet.png"))


def shots(renders):
    """Every still render as (variant/scenario, screenshot)."""
    return sorted((p.parent.relative_to(renders).as_posix(), p) for p in renders.rglob("screen.png")
                  if not p.parent.name.startswith("motion-"))


def size_of(shot):
    """The phone's screen in points, so a small phone is never judged against a large one."""
    tree = json.loads((shot.parent / "ui.json").read_text())
    frame = (tree[0] if isinstance(tree, list) else tree)["frame"]
    return f"{round(frame['width'])}x{round(frame['height'])}"


def references(folder):
    """Scenario name to picture."""
    found = {}
    for path in sorted(folder.rglob("*")):
        if path.suffix.lower() in {".png", ".jpg", ".jpeg", ".webp"}:
            found.setdefault(path.stem, path)
    if (folder / "map.txt").exists():
        for line in (folder / "map.txt").read_text().splitlines():
            if line.strip() and not line.startswith("#"):
                scenario, path = line.split(maxsplit=1)
                found[scenario] = folder / path.strip()
    return found


def git(repo, *args, **env):
    return subprocess.run(["git", "-C", str(repo), *args], check=True, capture_output=True, text=True,
                          env={**os.environ, **env}).stdout.strip()


def fetch_approved(repo, remote, into):
    """Unpacks the approved pictures into a folder. Returns their commit, or "" when there are none."""
    if not git(repo, "ls-remote", remote, f"refs/heads/{BRANCH}"):
        return ""
    git(repo, "fetch", "-q", "--depth", "1", remote, f"refs/heads/{BRANCH}")
    commit = git(repo, "rev-parse", "FETCH_HEAD")
    archive = subprocess.run(["git", "-C", str(repo), "archive", commit], check=True, capture_output=True)
    subprocess.run(["tar", "-x", "-C", str(into)], input=archive.stdout, check=True)
    return commit


def approve(renders, names, repo, remote):
    with tempfile.TemporaryDirectory() as folder, tempfile.TemporaryDirectory() as index:
        before = fetch_approved(repo, remote, folder)
        kept = 0
        for name, shot in shots(renders):
            variant, scenario = name.split("/", 1)
            if names and scenario not in names:
                continue
            target = Path(folder) / variant / f"{scenario}-{size_of(shot)}.webp"
            target.parent.mkdir(parents=True, exist_ok=True)
            fit(Image.open(shot)).save(target, quality=90, method=6)
            kept += 1
        if not kept:
            print("::error::nothing to approve")
            return 1
        env = {"GIT_INDEX_FILE": str(Path(index) / "index"), "GIT_WORK_TREE": folder}
        git(repo, "add", "-A", "-f", **env)
        commit = git(repo, "commit-tree", git(repo, "write-tree", **env), "-m", "Approved renders")
        # Refused if someone else approved in between; run it again.
        git(repo, "push", "-q", f"--force-with-lease=refs/heads/{BRANCH}:{before}", remote,
            f"{commit}:refs/heads/{BRANCH}")
        total = sum(p.stat().st_size for p in Path(folder).rglob("*.webp"))
        print(f"approved {kept}; {BRANCH} now holds {total / 1e6:.1f} MB")
    return 0


def against_approved(renders, out, repo, remote):
    with tempfile.TemporaryDirectory() as folder:
        fetch_approved(repo, remote, folder)
        rows, new = [], []
        for name, shot in shots(renders):
            kept = Path(folder) / f"{name}-{size_of(shot)}.webp"
            if not kept.exists():
                new.append(name)
                continue
            expected, render = Image.open(kept), Image.open(shot)
            score, where = compare(expected, render)
            rows.append((name, score, expected.convert("RGB"), render.convert("RGB"), where))
        for name in new:
            print(f"not approved yet: {name}")
        if rows:
            sheet(rows, out)
        changed = [row for row in rows if row[1] > CHANGED]
        for row in changed:
            print(f"::error::changed: {row[0]} ({row[1]:.2f}%)")
        if not rows and not new:
            print(f"::error::no renders in {renders}")
        return 1 if changed or new or not rows else 0


def against_references(renders, folder, out):
    pictures = references(folder)
    rows, unmatched = [], []
    for name, shot in shots(renders):
        scenario = name.split("/", 1)[1]
        if scenario not in pictures:
            unmatched.append(name)
            continue
        expected, render = Image.open(pictures[scenario]), Image.open(shot)
        score, where = compare(expected, render)
        rows.append((name, score, expected.convert("RGB"), render.convert("RGB"), where))
    for name in unmatched:
        print(f"no reference picture: {name}")
    if not rows:
        print("::error::no render had a reference picture")
        return 1
    sheet(rows, out)
    return 0


def test():
    failed = 0

    def expect(ok, what):
        nonlocal failed
        print("ok:" if ok else "FAILED:", what)
        failed += not ok

    def render(folder, moved):
        folder.mkdir(parents=True, exist_ok=True)
        picture = Image.new("RGB", (600, 1300), (12, 14, 30))
        ImageDraw.Draw(picture).rectangle([48, 400 + moved, 552, 480 + moved], fill="white")
        picture.save(folder / "screen.png")
        (folder / "ui.json").write_text('[{"frame": {"x": 0, "y": 0, "width": 402, "height": 874}}]')

    with tempfile.TemporaryDirectory() as temporary:
        base = Path(temporary)
        remote, repo = base / "remote.git", base / "repo"
        subprocess.run(["git", "init", "-q", "--bare", str(remote)], check=True)
        subprocess.run(["git", "init", "-q", str(repo)], check=True)
        for key, value in (("user.name", "test"), ("user.email", "test@example.com"), ("commit.gpgsign", "false")):
            git(repo, "config", key, value)
        renders, out = base / "renders", base / "out"
        render(renders / "light/home", 0)
        expect(approve(renders, [], repo, str(remote)) == 0, "a render is approved")
        expect(against_approved(renders, out, repo, str(remote)) == 0, "the same render passes")
        render(renders / "light/home", 24)
        expect(against_approved(renders, out, repo, str(remote)) == 1, "a moved button is caught")
        expect((out / "sheet.png").exists(), "with a sheet to look at")
        expect(approve(renders, ["home"], repo, str(remote)) == 0, "and can be approved")
        expect(git(remote, "rev-list", "--count", BRANCH) == "1", "which keeps no history")
        pictures = base / "pictures/any"
        pictures.mkdir(parents=True)
        Image.open(renders / "light/home/screen.png").save(pictures / "Picture.png")
        (base / "pictures/map.txt").write_text("home any/Picture.png\n")
        expect(against_references(renders, base / "pictures", out) == 0 and
               (out / "scores.txt").read_text().split()[0] == "0.00", "a reference named in map.txt scores 0")
    return failed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    how = parser.add_mutually_exclusive_group(required=True)
    how.add_argument("--references", type=Path)
    how.add_argument("--approved", action="store_true")
    how.add_argument("--approve", nargs="*", metavar="NAME")
    how.add_argument("--test", action="store_true")
    parser.add_argument("--renders", type=Path, default=ROOT / "build" / "renders")
    parser.add_argument("--out", type=Path, default=ROOT / "build" / "compare")
    args = parser.parse_args()
    if args.test:
        sys.exit(1 if test() else 0)
    if args.references:
        sys.exit(against_references(args.renders, args.references, args.out))
    if args.approved:
        sys.exit(against_approved(args.renders, args.out, ROOT, "origin"))
    sys.exit(approve(args.renders, args.approve, ROOT, "origin"))
