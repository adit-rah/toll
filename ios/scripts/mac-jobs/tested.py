"""What a test job's log says, and the answer made of it."""
import os
import re

import answers

MOST = 200
ELSEWHERE = re.compile(r"(?<![\w.~/])/(?:Users|private|var|tmp|Applications|Library|System|Volumes|opt|usr)/[^\s'\"`),:]*")


def ran(log):
    return sum(int(n) for n in re.findall(r"Test run with (\d+) tests?\b", log))


def failures(log):
    """Each failure with the lines after it, which carry the seed and the steps."""
    kept, after = [], 0
    for line in log.split("\n"):
        if re.search(r"\berror:|✘|recorded an issue|Fatal error", line):
            after = 30
        elif re.match(r"\s*[✔◇]|\[\d+/\d+\]", line):
            after = 0
        if after:
            after -= 1
            kept.append(line[:400])
    return kept


def verdict(log, status, timed_out, minutes):
    """Whether it passed, and in a sentence. None when this Mac is to blame, so it's tried again."""
    if timed_out:
        return False, f"It took over {minutes} minutes, so it was stopped."
    if status == 0:
        count = ran(log)
        return (True, f"{count} tests passed.") if count else (False, "No test ran: does the filter match one?")
    if re.search(r"No space left on device|database is locked", log):
        return None
    return False, "Tests failed." if ran(log) or "✘" in log else "It didn't get as far as the end of the tests."


def write(folder, job, passed, why, log, seconds, xcode, tree):
    os.makedirs(folder)
    log = ELSEWHERE.sub("(elsewhere)", log.replace(tree + "/", ""))
    asked = f"`{job['package']}`" + (f", filter `{job['filter']}`" if job["filter"] else "")
    lines = [f"# Tests of {asked}", "", f"{'Passed' if passed else 'Failed'}. {why}", "",
             f"Commit `{job['commit'][:7]}` · {xcode} · on macOS · {seconds} s · job {job['id']}", ""]
    if not passed:
        shown = failures(log) or [line[:400] for line in log.strip().split("\n") if not re.match(r"\[.*\d+ / \d+\]", line)]
        lines += ["```", *shown[-MOST:], "```"]
    answers._write(folder, "README.md", "\n".join(lines) + "\n")
    answers._write(folder, "result.txt", ("passed" if passed else "failed") + "\n")
