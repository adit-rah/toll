"""The mailbox: which jobs are asked for, and which comes next. Reads no clock and touches no file."""
import json
import re

NAME = re.compile(r"jobs/(\d{8}T\d{6}Z-[0-9a-f]{8})\.json")
COMMIT = re.compile(r"[0-9a-f]{40}")
BRANCH = re.compile(r"[A-Za-z0-9][A-Za-z0-9._/-]{0,150}")
VARIANT = re.compile(r"light|(dark|bold|ax5|xxxl)(-(dark|bold|ax5|xxxl)){0,2}")
PACKAGE = re.compile(r"[A-Za-z][A-Za-z0-9]{0,40}")
FILTER = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_./-]*( [A-Za-z0-9_][A-Za-z0-9_./-]*)*")
# In the order they're done.
KINDS = ("compile", "test", "render")
LONGEST = 20_000


class Rubbish(Exception):
    """A job file that asks for nothing doable. `job` has what an answer needs, if that much was there."""

    def __init__(self, why, job=None):
        super().__init__(why)
        self.job = job


def id_of(path):
    found = NAME.fullmatch(path)
    return found.group(1) if found else None


def good_branch(name):
    return (
        isinstance(name, str) and BRANCH.fullmatch(name) is not None
        and not any(bad in name for bad in ("..", "//", "/.", ".lock/"))
        and not name.endswith((".lock", "/", "."))
        and not name.startswith(("renders/", "mac/"))
    )


def read(job_id, text, ios):
    """The job in a file, with only known fields in it."""
    if len(text) > LONGEST:
        raise Rubbish("the file is too long")
    try:
        said = json.loads(text)
    except (ValueError, RecursionError):
        raise Rubbish("not JSON")
    if not isinstance(said, dict):
        raise Rubbish("not a job")
    kind, branch, commit = said.get("kind"), said.get("branch"), said.get("commit")
    if kind not in KINDS or not good_branch(branch):
        raise Rubbish("no known kind, or no usable branch")
    package, only = said.get("package") or "", said.get("filter") or ""
    if kind == "test" and not (isinstance(package, str) and PACKAGE.fullmatch(package)):
        raise Rubbish("a test needs a package")
    job = {"id": job_id, "kind": kind, "branch": branch, "commit": "", "scenarios": "",
           "variants": "light", "device": "",
           "package": package if kind == "test" else "", "filter": ""}
    if not isinstance(commit, str) or not COMMIT.fullmatch(commit):
        raise Rubbish("commit must be the full 40 characters", job)
    job["commit"] = commit
    for field in ("scenarios", "variants", "device", "ios"):
        value = said.get(field) or ""
        if not isinstance(value, str) or "\0" in value:
            raise Rubbish(f"{field} must be text", job)
        if field != "ios" and value.strip():
            job[field] = value.strip()
    if kind == "test" and only:
        if not isinstance(only, str) or len(only) > 200 or not FILTER.fullmatch(only):
            raise Rubbish("a filter is names, with a space between them", job)
        job["filter"] = only
    if not all(VARIANT.fullmatch(one) for one in job["variants"].split()):
        raise Rubbish("variants are light, dark, bold, ax5 and xxxl, or some joined, as in dark-ax5", job)
    if job["device"] and not re.fullmatch(r"[A-Za-z0-9 ().-]{1,60}", job["device"]):
        raise Rubbish("no such device", job)
    if (said.get("ios") or ios) != ios:
        raise Rubbish(f"only iOS {ios} is here", job)
    return job


def line_of(job):
    return job["kind"], job["branch"], job["package"]


def waiting(jobs, finished):
    """What's left to do, in order: compiles, tests, pictures, and the oldest of each first. And what a newer job replaced."""
    newest = {}
    for job in jobs:
        newest[line_of(job)] = max(job["id"], newest.get(line_of(job), ""))
    left = [j for j in jobs if j["id"] not in finished]
    todo = [j for j in left if newest[line_of(j)] == j["id"]]
    replaced = [j for j in left if newest[line_of(j)] != j["id"]]
    return sorted(todo, key=lambda j: (KINDS.index(j["kind"]), j["id"])), replaced


def shares(lines, count):
    """A job's pages for each simulator. Pages with steps or a launch of their own are the slow ones."""
    def cost(line):
        return 5 if ":" in line or line.startswith("motion ") or line == "new-list" else 1

    piles = [[] for _ in range(max(1, min(count, len(lines))))]
    for line in sorted(lines, key=cost, reverse=True):
        min(piles, key=lambda pile: sum(map(cost, pile))).append(line)
    return [sorted(pile, key=lines.index) for pile in piles]
