"""What a test job's log says, and the answer made of it."""
import os
import re

import answers

MOST = 200
ELSEWHERE = re.compile(r"(?<![\w.~/])/(?:Users|private|var|tmp|Applications|Library|System|Volumes|opt|usr)/[^\s'\"`),:]*")


def unfinished(log):
    """After a crash: the tests that had started and not ended, one of which it was."""
    ended = set(re.findall(r"[✔✘] Test (\S+\(.*?\)) (?:.*?)(?:passed|failed) after", log))
    return [name for name in re.findall(r"◇ Test (\S+\(.*?\)) started", log) if name not in ended]


def ran(log):
    return sum(int(n) for n in re.findall(r"Test run with (\d+) tests?\b", log))


def failures(log):
    """Each failure with the lines after it, which carry the seed and the steps."""
    kept, after = [], 0
    for line in log.split("\n"):
        if re.search(r"\berror:|✘|recorded an issue|Fatal error|^Undefined symbols", line):
            after = 30
        elif re.match(r"\s*[✔◇]|\[\d+ ?/ ?\d+\]|Failed frontend command", line):
            after = 0
        if after:
            after -= 1
            kept.append(line[:400])
    return kept


def verdict(log, status, timed_out, minutes):
    """Whether it passed, and in a sentence. None when this Mac is to blame, so it's tried again."""
    if timed_out:
        late = unfinished(log)
        return False, f"It took over {minutes} minutes, so it was stopped." + (
            " Still running: " + ", ".join(f"`{name}`" for name in late[:20]) + "." if late else "")
    if status == 0:
        count = ran(log)
        return (True, f"{count} tests passed.") if count else (False, "No test ran: does the filter match one?")
    if re.search(r"No space left on device|database is locked", log):
        return None
    return False, "Tests failed." if ran(log) or "✘" in log else "It didn't get as far as the end of the tests."


def write(folder, job, passed, why, log, seconds, xcode, tree):
    os.makedirs(folder)
    log = re.sub(r"\x1b\[[\d;]*m", "", log)
    log = ELSEWHERE.sub("(elsewhere)", log.replace(tree + "/", ""))
    asked = f"`{job['package']}`" + (f", filter `{job['filter']}`" if job["filter"] else "")
    lines = [f"# Tests of {asked}", "", f"{'Passed' if passed else 'Failed'}. {why}", "",
             f"Commit `{job['commit'][:7]}` · {xcode} · on macOS · {seconds} s · job {job['id']}", ""]
    if not passed:
        shown = failures(log) or [line[:400] for line in log.strip().split("\n") if not re.match(r"\[.*\d+ / \d+\]", line)]
        if "Fatal error" in log and unfinished(log):
            lines += ["It crashed while these ran: " + ", ".join(f"`{name}`" for name in unfinished(log)[:20]), ""]
        lines += ["```", *shown[-MOST:], "```"]
    answers._write(folder, "README.md", "\n".join(lines) + "\n")
    answers._write(folder, "result.txt", ("passed" if passed else "failed") + "\n")
