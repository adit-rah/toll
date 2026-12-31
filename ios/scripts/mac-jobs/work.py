"""Runs one contained process, such as the commit's own render.sh, in a clean environment, for so long at most."""
import os
import signal
import subprocess
import time

LIMIT = 30 * 60
PROFILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "job.sb")


class Work:
    def __init__(self, folder, tree, out, log, simulator, settings, first="", script="ios/scripts/render.sh",
                 limit=LIMIT, clock=time.time):
        self.limit, self.tree, self.settings = limit, tree, settings
        self.clock, self.began, self.timed_out, self.log = clock, clock(), False, log
        home = folder.at("home")
        env = {
            "HOME": home, "CFFIXED_USER_HOME": home, "TMPDIR": folder.at("tmp") + "/", "LANG": "en_US.UTF-8",
            "USER": "mac-jobs", "PATH": (first + ":" if first else "") + folder.at("tools", "axe-2.2.0") + ":/usr/bin:/bin:/usr/sbin:/sbin",
            **settings,
        }
        command = [
            "/usr/bin/sandbox-exec", "-f", PROFILE, "-D", f"SIMULATOR={'yes' if simulator else 'no'}",
            "-D", f"DEVICE={settings.get('UDID', 'none')}", "-D", f"TREE={tree}", "-D", f"OUT={folder.at('out')}", "-D", f"TMP={folder.at('tmp')}",
            "-D", f"JOBHOME={home}", "-D", f"HOME={os.path.expanduser('~')}",
            "/usr/bin/nice", "-n", "10", "/bin/bash", script, out]
        with open(log, "w") as said:
            self.process = subprocess.Popen(command, cwd=tree, env=env, stdin=subprocess.DEVNULL,
                                            stdout=said, stderr=said, start_new_session=True)
        # Ends by itself with the job, so the Mac is never kept awake for nothing.
        subprocess.Popen(["/usr/bin/caffeinate", "-i", "-w", str(self.process.pid)], stdin=subprocess.DEVNULL,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)

    def status(self):
        """None while it runs, else its exit status."""
        status = self.process.poll()
        if status is None and self.clock() - self.began > self.limit:
            self.timed_out = True
            self.end()
            status = self.process.returncode
        elif status is not None:
            # The log stream and the recorder are its children and may outlive it.
            end_group(self.process.pid)
            end_tests(self.tree)
        return status

    def seconds(self):
        return int(self.clock() - self.began)

    def end(self):
        if end_tests(self.tree):
            # Swift says what its tests had said only once they've ended.
            try:
                self.process.wait(5)
            except subprocess.TimeoutExpired:
                pass
        end_group(self.process.pid, self.process)

    def mark(self):
        return [self.process.pid, began(self.process.pid)]


def began(pid):
    """When a process began: with its number, that names one process for good."""
    return subprocess.run(["/bin/ps", "-o", "lstart=", "-p", str(pid)],
                          capture_output=True, text=True).stdout.strip()


def end_group(group, process=None, patience=10):
    for sign in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(group, sign)
            until = time.time() + patience
            while time.time() < until:
                if process:
                    process.poll()
                os.killpg(group, 0)
                time.sleep(0.1)
        except (ProcessLookupError, PermissionError):
            break
    if process:
        process.wait()


def end_tests(tree):
    """Swift runs tests in a process group of their own, so the job's end doesn't reach them."""
    said = subprocess.run(["/bin/ps", "-Axww", "-o", "pid=,command="], capture_output=True, text=True, errors="replace").stdout
    ours = [int(line.split()[0]) for line in said.split("\n") if f" --test-bundle-path {tree}/build/" in line]
    for pid in ours:
        end_group(pid)
    return ours


def end_leftovers(marks):
    """Jobs that outlived a crash of this program. Only what is certainly one of them."""
    for pid, start in marks:
        if start and began(pid) == start:
            end_group(pid)
