"""What goes back: pictures in the workflow's shape, or whether a commit compiles. Nothing about this Mac."""
import getpass
import os
import re
import shutil
import socket

PLACE = {"render": "renders/mac/", "compile": "renders/mac-compile/", "test": "renders/mac-test/"}
MARKS = re.compile(rb'"(crashReporterKey|sleepWakeUUID|bootSessionUUID|deviceIdentifierForVendor)"\s*:\s*"[^"]*",?')


def place(job):
    """The branch a job is answered on. Each package has its own, or one test's answer would hide another's."""
    return PLACE[job["kind"]] + (job["package"] + "/" if job["kind"] == "test" else "") + job["branch"]


def scrub(folder, root):
    """Takes this Mac's folders and names out of every file. Refuses if one is still there."""
    person = getpass.getuser().encode()
    host = socket.gethostname().split(".")[0].encode()
    for place, inner, files in os.walk(folder):
        for name in list(inner) + files:
            path = os.path.join(place, name)
            if os.path.islink(path) or name == ".git":
                shutil.rmtree(path) if os.path.isdir(path) and not os.path.islink(path) else os.remove(path)
                if name in inner:
                    inner.remove(name)
                continue
            if name in inner:
                continue
            with open(path, "rb") as file:
                was = file.read()
            now = was
            if not name.endswith((".png", ".mp4")):
                now = re.sub(re.escape(root.encode()) + rb"/slots/[^/\s]+/", b"", now)
                now = now.replace(root.encode(), b"(folder)").replace(os.path.expanduser("~").encode(), b"~")
                now = re.sub(rb"(/private)?/var/folders/[^/\s]+/[^/\s]+/", b"(temporary)/", now)
                now = MARKS.sub(b"", now)
                for word in filter(None, (person, host)):
                    now = re.sub(re.escape(word), b"someone", now, flags=re.I)
            if person in now:
                raise ValueError(f"{name} names someone")
            if now != was:
                with open(path, "wb") as file:
                    file.write(now)


def errors(log):
    """The compiler's errors, each with the lines that explain it."""
    found, lines = [], log.split("\n")
    for at, line in enumerate(lines):
        if re.match(r"(/|xcodebuild: )?.*?\berror: ", line) and not line.startswith(" "):
            block = [line]
            for more in lines[at + 1 : at + 12]:
                if not re.match(r"\s*(\d+ )?\s*\|", more) and not re.match(r"\d+ \|", more):
                    break
                block.append(more)
            text = "\n".join(block)
            if text not in found:
                found.append(text)
    return found


def blames_code(log):
    """Whether a failed build is the commit's fault: an error at a place in one of its files."""
    macs = re.search(r"No space left on device|Operation not permitted|database is locked", log)
    return bool(re.search(r"^/\S.*:\d+(:\d+)?: error: ", log, re.M)) and not macs


def compiled(folder, job, passed, log, seconds, xcode, why=None):
    """The answer to a compile, or to a picture job whose app didn't compile."""
    os.makedirs(folder)
    word = "passed" if passed else "failed"
    lines = [f"# {'Compile' if job['kind'] == 'compile' else 'Renders'}", "",
             f"{'Passed' if passed else 'The build failed'}. Commit `{job['commit'][:7]}` · {xcode} · "
             f"iOS simulator, Debug · job {job['id']}", ""]
    found = [] if passed else errors(log)
    if why:
        lines += [why, ""]
    if found:
        lines += [f"{len(found)} errors:", "", "```", "\n\n".join(found), "```"]
    elif not passed and not why:
        lines += ["No error was named. The end of the log is in `log-end.txt`."]
    _write(folder, "README.md", "\n".join(lines) + "\n")
    _write(folder, "result.txt", word + "\n")
    _write(folder, "timings.txt", "".join(f"{k}: {v} s\n" for k, v in seconds.items()))
    if log:
        end = "\n".join(line[:400] for line in log.split("\n")[-150:])
        _write(folder, "log-end.txt", end)


def refused(folder, job, why):
    os.makedirs(folder)
    _write(folder, "README.md", f"# Not done\n\n{why}\n\nCommit `{job['commit'][:7]}` · job {job['id']}\n")
    _write(folder, "result.txt", "failed\n")


def gathered(folder, job, parts, lines, seconds):
    """One answer from the parts several simulators made: the same folders, one table, one set of times."""
    os.makedirs(folder)
    rows, heads, times = {}, [], []
    for part in parts:
        with open(os.path.join(part, "README.md")) as file:
            text = file.read()
        head, _, table = text.partition("| Scenario |")
        heads.append((head, "| Scenario |" + "\n".join(table.split("\n")[:2])))
        for row in table.split("\n")[2:]:
            if row.startswith("| `"):
                rows[row[3:].split("` |", 1)[0]] = row
        for variant in job["variants"].split():
            if os.path.isdir(os.path.join(part, variant)):
                shutil.copytree(os.path.join(part, variant), os.path.join(folder, variant), dirs_exist_ok=True)
        if not os.path.exists(os.path.join(part, "timings.txt")):
            continue
        with open(os.path.join(part, "timings.txt")) as file:
            times += [line for line in file.read().split("\n") if re.match(r"\S+/\S+: ", line)]
    missing = [f"{variant}: {line}" for line in lines for variant in job["variants"].split()
               if line not in rows or not _drawn(folder, variant, line)]
    if missing:
        raise ValueError(f"{len(missing)} pages have no folder, such as {missing[0]}")
    head, columns = heads[0]
    ordered = [rows[line] for line in lines if line in rows]
    _write(folder, "README.md", head + columns + "\n" + "\n".join(ordered) + f"\n\nJob {job['id']}.\n")
    count = len(lines) * len(job["variants"].split())
    totals = [f"total {k}: {v} s" for k, v in seconds.items()] + [f"pictures: {count}, simulators: {len(parts)}"]
    _write(folder, "timings.txt", "\n".join(times + totals) + "\n")


def _drawn(folder, variant, line):
    # The name render.sh gives a page's folder.
    name = re.sub(r"^-|-$", "", re.sub(r"[^A-Za-z0-9]+", "-", line))[:60]
    return os.path.isdir(os.path.join(folder, variant, name))


def _write(folder, name, text):
    with open(os.path.join(folder, name), "w") as file:
        file.write(text)
