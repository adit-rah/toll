"""git, and nothing else, between this Mac and GitHub: fetching jobs and commits, pushing answers."""
import os
import shutil
import subprocess
import tempfile

import box

JOBS = "refs/heads/mac/jobs"
HERE = "refs/heads/renders/mac-here"
AUTHOR = ["-c", "user.name=mac-jobs", "-c", "user.email=mac-jobs@users.noreply.github.com"]
SIGN_IN = ["-c", "credential.helper=", "-c", "credential.helper=!gh auth git-credential"]


class Unreachable(Exception):
    """GitHub didn't answer. Nothing is known; ask again later."""


def git(arguments, cwd=None, sign_in=False, timeout=300, text=True):
    """git without anyone's settings or hooks. Only a push is signed in."""
    env = {
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"), "GIT_CONFIG_GLOBAL": "/dev/null",
        "GIT_CONFIG_NOSYSTEM": "1", "GIT_TERMINAL_PROMPT": "0", "LANG": "en_US.UTF-8",
        "HOME": os.path.expanduser("~") if sign_in else "/var/empty",
    }
    command = ["git", "-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false", "-c", "gc.auto=0"]
    try:
        return subprocess.run(command + (SIGN_IN if sign_in else []) + arguments, cwd=cwd, env=env,
                              stdin=subprocess.DEVNULL, capture_output=True, text=text, timeout=timeout)
    except subprocess.TimeoutExpired:
        raise Unreachable("git took too long")


class Post:
    def __init__(self, clone, remote, tmp, sign_in=True):
        self.clone, self.remote, self.tmp, self.sign_in = clone, remote, tmp, sign_in
        self.read = {}

    def _here(self, *arguments, text=True):
        return git(["-C", self.clone, *arguments], text=text)

    def _fetch(self, source, target):
        """False if GitHub answered that there's no such branch."""
        if self._here("fetch", "-q", "--no-tags", self.remote, f"+{source}:{target}").returncode == 0:
            return True
        asked = self._here("ls-remote", self.remote, source)
        if asked.returncode != 0 or asked.stdout.strip():
            raise Unreachable("the fetch didn't work")
        return False

    def files(self):
        """Every job file there is: its id and its text."""
        if self._fetch(JOBS, "refs/mac/jobs"):
            names = self._here("ls-tree", "-r", "--name-only", "-z", "refs/mac/jobs").stdout.split("\0")
            for name in names:
                job_id = box.id_of(name)
                if job_id and job_id not in self.read:
                    said = self._here("cat-file", "blob", f"refs/mac/jobs:{name}", text=False).stdout
                    self.read[job_id] = said.decode("utf-8", "replace")
        return self.read

    def on_branch(self, commit, branch):
        """Whether that commit is on that branch of the repo itself, which a fork's never is."""
        if not self._fetch(f"refs/heads/{branch}", "refs/mac/asked"):
            return False
        return self._here("merge-base", "--is-ancestor", commit, "refs/mac/asked").returncode == 0

    def check_out(self, tree, commit):
        """A worktree at exactly that commit. Its build folder stays, so the next build is short."""
        if not os.path.isdir(tree):
            self._need(self._here("worktree", "prune"))
            self._need(self._here("worktree", "add", "-q", "--detach", tree, commit))
        self._need(git(["-C", tree, "checkout", "-q", "--force", "--detach", commit]))
        self._need(git(["-C", tree, "clean", "-qffdx", "-e", "/build"]))

    @staticmethod
    def _need(done):
        if done.returncode != 0:
            raise OSError(f"git: {done.stderr.strip()[-300:]}")

    def push(self, folder, branch, subject):
        """The folder as the one commit of a branch under renders/, over whatever was there."""
        target = f"refs/heads/{branch}"
        if not branch.startswith("renders/mac") or git(["check-ref-format", target]).returncode != 0:
            raise ValueError(f"not a place for answers: {branch}")
        # Made apart from the folder, so nothing a job left in it can steer git.
        own = tempfile.mkdtemp(dir=self.tmp)
        try:
            here = [f"--git-dir={own}", f"--work-tree={folder}"]
            self._need(git([f"--git-dir={own}", "init", "-q"]))
            self._need(git(here + ["add", "-A", "-f", "."], cwd=folder))
            self._need(git(here + AUTHOR + ["commit", "-qm", subject], cwd=folder))
            sent = git(here + ["push", "-qf", self.remote, f"HEAD:{target}"], cwd=folder, sign_in=self.sign_in)
            if sent.returncode != 0:
                raise Unreachable("the push didn't arrive")
        finally:
            shutil.rmtree(own, ignore_errors=True)
