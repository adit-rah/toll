#!/usr/bin/env python3
"""Moves what an older branch wrote in shared lists to the parts' own files, as
train.sh merges it, so its owner doesn't have to. Run in the train's checkout.

  move-lists.py strip <branch> <notes>   prints the commit to merge in the branch's place: the branch
                                         with its list edits taken out, noted in <notes>
  move-lists.py apply <notes>            after that merge, writes them into those files
"""
import ast
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

SCREENS = "ios/Packages/Screens"
MANIFEST = f"{SCREENS}/Package.swift"
LIST = f"{SCREENS}/Sources/AllPages/AllPages.swift"
TEST = f"{SCREENS}/Tests/AllPagesTests/AllPagesTests.swift"
WALLS = "ios/scripts/check-walls.py"
# check-walls.py before each package said what it may import in a file of its own.
MAY = re.compile(r"^MAY_IMPORT = \{\n.*?^\}\n", re.M | re.S)
NOT_YET = re.compile(r"(?:  ///[^\n]*\n)*  static let notYet: Set<String> = (\[[^\]]*\]|\{.*?\n  \}\(\))\n", re.S)


def git(*args, check=True):
    done = subprocess.run(["git", *args], capture_output=True, text=True)
    if check and done.returncode:
        sys.exit(f"git {' '.join(args)}: {done.stderr.strip()}")
    return done.stdout if not done.returncode else None


def at(ref, path):
    return git("show", f"{ref}:{path}", check=False) or ""


def manifest(ref):
    """{target: its dependencies, as package/product or a target's name}, and the library products."""
    with tempfile.TemporaryDirectory() as folder:
        (Path(folder) / "Screens").mkdir()
        (Path(folder) / "Screens/Package.swift").write_text(at(ref, MANIFEST))
        dumped = subprocess.run(["swift", "package", "--package-path", f"{folder}/Screens", "dump-package"],
                                capture_output=True, text=True, check=True).stdout
    dumped = json.loads(dumped)
    targets = {}
    for target in dumped["targets"]:
        targets[target["name"]] = [
            d["byName"][0] if "byName" in d else f"{d['product'][1]}/{d['product'][0]}" if "product" in d
            else d["target"][0]
            for d in target["dependencies"]]
    return targets, {p["name"] for p in dumped["products"]}


def state(ref):
    """What the old lists at <ref> say: {feature: its file's lines}, and the pages not built."""
    targets, products = manifest(ref)
    plain = {"Promises/Promises", "Promises/Pages", "Look/Words"}
    testing = {"ScreenCheck", "Promises/StandIns"}
    names = sorted(t[:-5] for t in targets if t.endswith("Pages") and t not in ("AllPages",))
    files = {name: [] for name in names}
    types = re.findall(r"^\s*(\w+)\.self,?\s*$|[\[,]\s*(\w+)\.self", at(ref, LIST), re.M)
    for name in [a or b for a, b in types]:
        where = git("grep", "-lE", rf"(struct|enum|class) {name}\b", ref, "--", f"{SCREENS}/Sources", check=False)
        folder = re.search(r"Sources/(\w+)Pages/", where or "")
        if folder and folder[1] in files:
            files[folder[1]].append(f"feature {name}")
    for name in names:
        own = [d for d in targets[f"{name}Pages"] if d not in plain]
        tests = [d for d in targets.get(f"{name}PagesTests", [])
                 if d not in plain | testing | set(own) | {f"{name}Pages"}]
        files[name] += [f"needs {d}" for d in own] + [f"tests {d}" for d in tests]
        if f"{name}Pages" in products:
            files[name].append("library")
    others = [t for t in targets if not re.fullmatch(r"\w+Pages(Tests)?|ScreenCheck|AllPagesTests|AllPages", t)]
    for other in others:
        loads = [d for d in targets[other] if d not in plain | testing]
        owner = next((d[:-5] for d in loads if d in {f"{n}Pages" for n in names}), names[0] if names else "")
        if owner:
            files[owner].append(" ".join(["suite", other, *loads]))
    found = NOT_YET.search(at(ref, TEST))
    return files, set(re.findall(r'"([^"]+)"', found[1])) if found and found[1].startswith("[") else set()


def screens(base, branch, put):
    """The features' entries in Screens/Package.swift, AllPages and its test."""
    if not Path(f"{SCREENS}/Features").is_dir() or "let features" not in at(branch, MANIFEST):
        return {}
    changed = [p for p in (MANIFEST, LIST, TEST) if at(base, p) != at(branch, p)]
    if not changed:
        return {}
    was, later_was = state(base)
    now, later_now = state(branch)
    added = {n: [line for line in now[n] if line not in was.get(n, [])] for n in now}
    removed = {n: [line for line in was.get(n, []) if line not in now[n]] for n in now}
    for path in (MANIFEST, LIST):
        if path in changed:
            put(path, at(base, path))
    before = NOT_YET.search(at(base, TEST))
    if TEST in changed and before:
        put(TEST, NOT_YET.sub(lambda _: before[0], at(branch, TEST), count=1))
    return {"added": {n: v for n, v in added.items() if v}, "removed": {n: v for n, v in removed.items() if v},
            "later": sorted(later_now - later_was), "built": sorted(later_was - later_now)}


def may(text):
    found = MAY.search(text)
    return ast.literal_eval(found[0].partition("=")[2].strip()) if found else {}


def walls(base, branch, put):
    """What it added to or took from check-walls.py's table of imports."""
    then, text = MAY.search(at(base, WALLS)), at(branch, WALLS)
    if MAY.search(at("HEAD", WALLS)) or not then or not MAY.search(text) or MAY.search(text)[0] == then[0]:
        return {}
    was, now = may(at(base, WALLS)), may(text)
    change = {key: [sorted(now.get(key, set()) - was.get(key, set())), sorted(was.get(key, set()) - now.get(key, set()))]
              for key in {*was, *now}}
    put(WALLS, MAY.sub(lambda _: then[0], text, count=1))
    return {"walls": {key: v for key, v in change.items() if v != [[], []]}}


SAVED = "ios/Packages/SavedFiles/Sources/SavedFiles/SavedList.swift"
AUDIT = "ios/Packages/SavedFiles/Tests/SavedFilesTests/Audit"
WRITERS = f"{AUDIT}/Writers.swift"


def closing(text, at_):
    """Just past the bracket that closes the one at <at_>, skipping strings and comments."""
    deep = 0
    for token in re.finditer(r'"(?:\\.|[^"\\\n])*"|//[^\n]*|[()\[\]{}]', text[at_:]):
        if token[0] in "([{":
            deep += 1
        elif token[0] in ")]}":
            deep -= 1
            if not deep:
                return at_ + token.end()
    sys.exit("a bracket is never closed")


def rows(text):
    """{name: (start, end)} of each named row, with the comment above it."""
    found = {}
    for m in re.finditer(r"((?:^  //[^\n]*\n)*)^  (?:public )?static let (\w+) = Saved(\()", text, re.M):
        found[m[2]] = (m.start(), closing(text, m.start(3)) + 1)
    return found


def in_app(text):
    """The names typed in `app`, not those inside the rows typed there."""
    m = re.search(r"static let app = \[", text)
    if not m:
        return set()
    body = re.sub(r'"(?:\\.|[^"\\\n])*"|//[^\n]*', "", text[m.end() : closing(text, m.end() - 1) - 1])
    while re.search(r"\([^()]*\)|\[[^\[\]]*\]", body):
        body = re.sub(r"\([^()]*\)|\[[^\[\]]*\]", "", body)
    return set(re.findall(r"(?<![.\w])[a-z]\w*(?![\w(])", body))


def bare(code):
    return re.sub(r"\s|//[^\n]*", "", code)


def there(folder, prefix):
    """The text of each of a list's files as the train has them."""
    listed = git("ls-tree", "-r", "--name-only", "HEAD", "--", folder).split()
    return [at("HEAD", p) for p in listed if re.fullmatch(rf"{prefix}(\+\w+)?\.swift", p.rsplit("/", 1)[-1])]


def saved(base, branch, put, part):
    """The app's new saved files, out of SavedList into a file of the part's own."""
    if "+ found" not in at("HEAD", SAVED):
        return {}
    was, text = at(base, SAVED), at(branch, SAVED)
    spans = rows(text)
    new = [n for n in spans if n not in rows(was) and n in in_app(text)]
    if not new:
        return {}
    # One the train already has, from a branch this one shares work with, isn't declared again.
    have = {name: bare(t[a:b]) for t in there(SAVED.rsplit("/", 1)[0], "SavedList") for name, (a, b) in rows(t).items()}
    for name in new:
        if name in have and have[name] != bare(text[slice(*spans[name])]):
            sys.exit(f"the list has another {name}")
    add = [n for n in new if n not in have]
    lines = "".join(text[a:b] for a, b in (spans[n] for n in add))
    for a, b in sorted((spans[n] for n in new), reverse=True):
        text = text[:a] + text[b:]
    start = text.index("static let app = [")
    end = closing(text, text.index("[", start))
    app = text[start:end]
    for name in new:
        app = re.sub(rf"(?<=[\[ \n]){name},[ \n]?|,\s*{name}(?=\s*\])", "", app, count=1)
    text = text[:start] + app + text[end:]
    put(SAVED, text)
    var = part[0].lower() + part[1:] + "Rows"
    return {} if not add else {f"ios/Packages/SavedFiles/Sources/SavedFiles/SavedList+{part}.swift":
            f"import Promises\n\nextension Saved {{\n{lines}\n  static let {var}: [Saved] = [{', '.join(add)}]\n}}\n"}


def writer_items(text):
    """Each `Writer(…)` in the list, as typed, with the comment above it."""
    found = []
    for m in re.finditer(r"((?:^ +//[^\n]*\n)*)^ +Writer(\()", text, re.M):
        end = closing(text, m.start(2))
        found.append((m.start(), end + 2, text[m.start() : end]))
    return found


def writers(base, branch, put, part):
    """The new writers, likewise."""
    if "+ found" not in at("HEAD", WRITERS):
        return {}
    was, text = at(base, WRITERS), at(branch, WRITERS)
    path = lambda item: re.sub(r",\s*\d.*", "", bare(item), flags=re.S)
    paths = {path(item) for _, _, item in writer_items(was)}
    new = [w for w in writer_items(text) if path(w[2]) not in paths]
    if not new:
        return {}
    have = {path(i): bare(i) for t in there(AUDIT, "Writers") for _, _, i in writer_items(t)}
    for _, _, item in new:
        if path(item) in have and have[path(item)] != bare(item):
            sys.exit(f"the writers already say something else about {path(item)}")
    items = "".join(f"{item},\n" for _, _, item in new if path(item) not in have)
    for a, b, _ in reversed(new):
        text = text[:a] + text[b:]
    put(WRITERS, text)
    var = part[0].lower() + part[1:] + "Writers"
    return {} if not items else {f"{AUDIT}/Writers+{part}.swift":
            f"extension Writer {{\n  static let {var}: [Writer] = [\n{items}  ]\n}}\n"}


def strip(branch, notes):
    base = git("merge-base", "HEAD", branch).strip()
    # The branch's tree with its list edits taken back, without touching any checkout.
    with tempfile.TemporaryDirectory() as folder:
        env = {**os.environ, "GIT_INDEX_FILE": f"{folder}/index"}

        def index(*args, text=None):
            return subprocess.run(["git", *args], env=env, input=text, capture_output=True, text=True,
                                  check=True).stdout

        def put(path, content):
            blob = index("hash-object", "-w", "--stdin", text=content).strip()
            mode = index("ls-files", "-s", "--", path).split()[0]
            index("update-index", "--cacheinfo", f"{mode},{blob},{path}")

        def take_back(path, content):
            # A file with nothing else changed is given the train's text: the same on both sides is clean,
            # whatever git takes for the older one when two branches have shared work.
            here = git("show", f"HEAD:{path}", check=False)
            put(path, here if here is not None and content == at(base, path) else content)

        index("read-tree", branch)
        part = "".join(w.title() for w in re.sub(r"^.*/(p\d+-)?", "", branch).split("-"))
        files = {**saved(base, branch, take_back, part), **writers(base, branch, take_back, part)}
        moved = {**screens(base, branch, take_back), **walls(base, branch, take_back),
                 **({"files": files} if files else {})}
        Path(notes).write_text(json.dumps(moved))
        tip = git("rev-parse", branch).strip()
        if moved:
            tree = index("write-tree").strip()
            tip = git("commit-tree", tree, "-p", tip, "-m",
                      f"{branch.removeprefix('origin/')}: its lists in the parts' own files").strip()
    print(tip)


def declare(changes):
    """Writes each change into its package's Walls."""
    for key, (added, removed) in changes.items():
        package, _, target = key.partition("/")
        file = Path(f"ios/Packages/{package}/Walls")
        lines = file.read_text().splitlines() if file.exists() else [
            "# What each target may import; * is any not named (docs/architecture.md, \"Parts and walls\")."]
        start = f"{target or '*'}: "
        row = next((i for i, line in enumerate(lines) if line.startswith(start)), None)
        names = set(lines[row][len(start):].split()) if row is not None else set()
        names = sorted((names | set(added)) - set(removed), key=lambda n: (n != "Foundation", n))
        new = [start + " ".join(names)] if names else []
        lines[row if row is not None else len(lines) : (row + 1) if row is not None else len(lines)] = new
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text("".join(f"{line}\n" for line in lines))
        subprocess.run(["git", "add", str(file)], check=True)


def apply(notes):
    moved = json.loads(Path(notes).read_text())
    declare(moved.get("walls", {}))
    for path, content in moved.get("files", {}).items():
        Path(path).write_text(content)
        subprocess.run(["git", "add", path], check=True)
    if "added" not in moved:
        return
    folder = Path(f"{SCREENS}/Features")
    files = {f.name: f.read_text().splitlines() for f in folder.iterdir()}
    for name, lines in moved["removed"].items():
        files[name] = [line for line in files.get(name, []) if line not in lines]
    for name, lines in moved["added"].items():
        have = files.setdefault(name, [])
        have += [line for line in lines if line not in have]
    for name in files:
        files[name] = [line for line in files[name] if line.removeprefix("later ") not in moved["built"]]
    listed = {line for lines in files.values() for line in lines}
    for page in moved["later"]:
        if f"later {page}" in listed:
            continue
        # With the first of the branch's features that names it.
        naming = [n for n in [*moved["added"], *sorted(files)] if n in files and subprocess.run(
            ["grep", "-rqF", f'"{page}"', f"{SCREENS}/Sources/{n}Pages"]).returncode == 0]
        files[(naming or sorted(files))[0]].append(f"later {page}")
    for name, lines in files.items():
        (folder / name).write_text("".join(f"{line}\n" for line in lines))
    subprocess.run(["git", "add", str(folder)], check=True)


if __name__ == "__main__":
    {"strip": strip, "apply": apply}[sys.argv[1]](*sys.argv[2:])
