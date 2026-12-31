"""The loop. A line for building and one for pictures, side by side; every job gets an answer."""
import datetime
import os
import re
import shutil
import subprocess
import time

import answers
import box
import guest
import tested
from post import Unreachable
from took import Took
from work import Work, end_leftovers, end_tests

LOOK = 15
HERE = 300
TRIES = 2
FAILURES = 3
TEST = 7 * 60


class Shift:
    def __init__(self, folder, post, sims, xcode, simulators=1, say=print, clock=time.time,
                 may_work=None, work=Work, tight=guest.tight):
        self.folder, self.post, self.sims, self.xcode, self.count = folder, post, sims, xcode, simulators
        self.say, self.clock, self.work, self.tight = say, clock, work, tight
        self.may_work = may_work or (lambda: guest.why_not(folder.root))
        self.building = self.drawing = None
        self.looked = self.told = self.tidied = self.worked = 0
        self.paused = self.why = self.net = None
        self.tested = False
        self.stopping, self.failures, self.last_state = False, 0, None
        self.checked, self.jobs = {}, {}
        self.answered = set(folder.read("done.json", []))
        self.times, self.took = {}, Took(folder)
        end_leftovers(folder.read("running.json", []))
        end_tests(folder.at("slots", "tests"))
        shutil.rmtree(folder.at("tmp"), ignore_errors=True)
        os.makedirs(folder.at("tmp"))

    # One turn of the loop.
    def tick(self):
        self._watch()
        if self.clock() - self.looked >= LOOK:
            self.looked = self.clock()
            self._outside(self._look)
            self._outside(self._send)
            self.why = self.may_work()
            if not (self.stopping or self.paused or self.why):
                self._start()
            self._outside(self._tell)
            self._rest()

    def finished(self):
        return self.stopping and not self.building and not self.drawing

    def stop(self, now=False):
        self.stopping = True
        if now:
            for item in filter(None, (self.building, self.drawing)):
                for one in item["works"]:
                    one.end()
                # It was ended on purpose, so it isn't a failed try.
                self._count(item["job"], -1)
            self.building = self.drawing = None
            self._mark()

    def goodbye(self):
        self._outside(self._send)
        self._outside(lambda: self._tell("away"))
        self.sims.rest()

    def _outside(self, act):
        try:
            act()
            self.net = None
        except Unreachable as error:
            if not self.net:
                self.say(f"GitHub can't be reached ({error}); trying again")
            self.net = str(error)
        except OSError as error:
            self.say(f"this Mac: {error}")

    # What's asked for.
    def _look(self):
        for job_id, text in self.post.files().items():
            if job_id in self.jobs or job_id in self.answered:
                continue
            try:
                self.jobs[job_id] = box.read(job_id, text, self.sims.ios)
            except box.Rubbish as error:
                self.say(f"{job_id}: {error}")
                if error.job:
                    self.jobs[job_id] = error.job
                    self._refuse(error.job, str(error))
                else:
                    self._finish(job_id)

    def waiting(self):
        todo, replaced = box.waiting(self.jobs.values(), self.answered | self._pending())
        busy = {item["job"]["id"] for item in (self.building, self.drawing) if item}
        for job in replaced:
            if job["id"] not in busy:
                self.say(f"{job['id']}: replaced by a newer one")
                self._finish(job["id"])
        return [job for job in todo if job["id"] not in busy]

    # Starting.
    def _start(self):
        todo = self.waiting()
        if self.tested and not self.drawing:
            # Turn about: a long line of tests would keep a picture job's app unbuilt and that line empty.
            todo.sort(key=lambda job: {"compile": 0, "render": 1, "test": 2}[job["kind"]])
        for job in todo:
            if job["kind"] == "test":
                # Beside pictures only while memory is plentiful. Never beside a compile: they share a line.
                if not self.building and not (self.drawing and self.tight()) and self._may(job):
                    self._begin(self._test, job)
                continue
            has_app = os.path.isdir(self.app(job))
            if job["kind"] == "render" and has_app:
                if not self.drawing and self._may(job):
                    self._begin(self._draw, job)
            elif not self.building and self._may(job):
                self._begin(self._build, job)

    def app(self, job):
        return self.folder.at("apps", job["commit"], "Toll.app")

    def _may(self, job):
        """Whether the commit is ours to run and has a try left. Answers it if not."""
        try:
            if not self.checked.get(job["id"]):
                if not self.post.on_branch(job["commit"], job["branch"]):
                    self._refuse(job, f"That commit isn't on the branch `{job['branch']}` of this repo.")
                    return False
                self.checked[job["id"]] = True
        except Unreachable as error:
            self.net = str(error)
            return False
        if self.folder.read("tries.json", {}).get(job["id"], 0) >= TRIES:
            self._refuse(job, f"The Mac started this {TRIES} times and couldn't finish it. {self.times.get(job['id'], '')}")
            return False
        return True

    def _begin(self, act, job):
        try:
            # On disk before it starts, so a job that takes the Mac down with it can't do so for ever.
            self._count(job, 1)
            act(job)
            self._mark()
            self.say(f"{job['id']}: {act.__name__[1:]} {job['branch']} {job['commit'][:7]}")
        except OSError as error:
            self.say(f"{job['id']}: couldn't start: {error}")
            self._failed(job, "It couldn't be started.")

    def _build(self, job):
        tree = self.folder.at("slots", "build-1")
        self.post.check_out(tree, job["commit"])
        log = self.folder.at("logs", f"{job['id']}-build.log")
        settings = {
            # Some commits build for one simulator by its id, so it's told one of ours.
            "BUILD_ONLY": "1", "UDID": self.sims.take(1)[0],
            # The sandboxes of xcodebuild and Swift can't start inside this one.
            "XCODEBUILD_ARGS": "-IDEPackageSupportDisableManifestSandbox=YES "
                               "-IDEPackageSupportDisablePluginExecutionSandbox=YES "
                               "OTHER_SWIFT_FLAGS=-disable-sandbox" + (" -jobs 4" if self.tight() else ""),
        }
        out = self.folder.at("out", job["id"] + "-build")
        self.building = {"job": job, "tree": tree, "works": [self.work(self.folder, tree, out, log, True, settings)]}
        self.tested = False

    def _test(self, job):
        tree = self.folder.at("slots", "tests")
        self.post.check_out(tree, job["commit"])
        if not os.path.isdir(os.path.join(tree, "ios/Packages", job["package"], "Tests")):
            return self._refuse(job, f"That commit has no package `{job['package']}` with tests.")
        log = self.folder.at("logs", f"{job['id']}-test.log")
        settings = {"PACKAGE": job["package"], "FILTER": job["filter"], "JOBS": "4" if self.tight() else ""}
        script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "test.sh")
        one = self.work(self.folder, tree, self.folder.at("out", job["id"]), log, False, settings,
                        script=script, limit=TEST)
        self.building = {"job": job, "tree": tree, "works": [one], "log": log}
        self.tested = True

    def _draw(self, job):
        tree = self._tree(1, job)
        lines = [line.strip() for line in job["scenarios"].split("\n") if line.strip()] or self._all(tree)
        if len(lines) == 1:
            lines = self._set(tree, lines[0], job) or lines
        if "bold" in job["variants"] and not self._knows(tree, "bold"):
            return self._refuse(job, "That commit's render.sh has no bold.")
        piles = box.shares(lines, self.count)
        udids = self.sims.take(len(piles), job["device"])
        if udids is None:
            self._refuse(job, f"There's no `{job['device']}` simulator with iOS {self.sims.ios}.")
            return
        works, outs = [], []
        for number, (pile, udid) in enumerate(zip(piles, udids), 1):
            tree = self._tree(number, job)
            # Each its own copy, because the script signs the app where it is. A copy costs no space.
            app = self.folder.at("tmp", f"{job['id']}-{number}", "Toll.app")
            os.makedirs(os.path.dirname(app), exist_ok=True)
            subprocess.run(["/bin/cp", "-cR", self.app(job), app], check=False)
            out = self.folder.at("out", f"{job['id']}-{number}")
            settings = {"APP": app, "UDID": udid, "SCENARIOS": "\n".join(pile), "VARIANTS": job["variants"]}
            log = self.folder.at("logs", f"{job['id']}-{number}.log")
            works.append(self.work(self.folder, tree, out, log, True, settings, first=self._shim(tree)))
            outs.append(out)
        self.drawing = {"job": job, "works": works, "outs": outs, "lines": lines}

    def _tree(self, number, job):
        tree = self.folder.at("slots", f"pictures-{number}")
        self.post.check_out(tree, job["commit"])
        return tree

    @staticmethod
    def _knows(tree, word):
        with open(os.path.join(tree, "ios/scripts/render.sh")) as file:
            return word in file.read()

    def _shim(self, tree):
        return "" if self._knows(tree, "${APP:-}") else os.path.join(os.path.dirname(os.path.abspath(__file__)), "shim")

    @staticmethod
    def _all(tree):
        with open(os.path.join(tree, "ios/scripts/render.sh")) as file:
            return re.search(r'^ALL="([^"]*)"', file.read(), re.M).group(1).split()

    @staticmethod
    def _set(tree, name, job):
        """The lines of a set such as `looks`. Its own script would pick simulators that aren't the job's."""
        path = os.path.join(tree, "ios/scripts", name + ".txt")
        if not re.fullmatch(r"[a-z-]+", name) or not os.path.isfile(path):
            return None
        largest, small = "light" not in job["variants"].split(), " SE " in job["device"] + " "
        lines = []
        with open(path) as file:
            for line in map(str.strip, file):
                if not line or line.startswith("#"):
                    continue
                mark = re.match(r"(big |view )?", line).group(0)
                if (largest and mark != "big ") or (small and mark == "view "):
                    continue
                lines.append(line[len(mark):])
        return lines

    # Ending.
    def _watch(self):
        for name, end in (("building", self._built), ("drawing", self._drawn)):
            item = getattr(self, name)
            if item and all([one.status() is not None for one in item["works"]]):
                setattr(self, name, None)
                self.worked = self.clock()
                self._mark()
                try:
                    end(item)
                except (OSError, ValueError, AttributeError, IndexError) as error:
                    self.say(f"{item['job']['id']}: {error}")
                    self._failed(item["job"], "Its result couldn't be put together.")

    def _tested(self, item):
        job, one = item["job"], item["works"][0]
        with open(item["log"], errors="replace") as file:
            log = file.read()
        found = tested.verdict(log, one.process.returncode, one.timed_out, TEST // 60)
        if not found:
            return self._failed(job, "The tests stopped oddly.")
        passed, why = found
        self.say(f"{job['id']}: tests {'passed' if passed else 'failed'} in {one.seconds()} s")
        self.failures = 0
        self.took.add("test", one.seconds())
        self._answer(job, lambda to: tested.write(to, job, passed, why, log, one.seconds(), self.xcode, item["tree"]))

    def _built(self, item):
        if item["job"]["kind"] == "test":
            return self._tested(item)
        job, one = item["job"], item["works"][0]
        try:
            with open(os.path.join(item["tree"], "build", "render-derived.log"), errors="replace") as file:
                log = file.read()
        except FileNotFoundError:
            log = ""
        passed = one.process.returncode == 0
        self.say(f"{job['id']}: build {'passed' if passed else 'failed'} in {one.seconds()} s")
        if passed:
            self.failures = 0
            self.took.add("compile", one.seconds())
            made = os.path.join(item["tree"], "build/render-derived/Build/Products/Debug-iphonesimulator/Toll.app")
            home = os.path.dirname(self.app(job))
            shutil.rmtree(home, ignore_errors=True)
            os.makedirs(home)
            if subprocess.run(["/bin/cp", "-cR", made, home]).returncode != 0:
                shutil.rmtree(home, ignore_errors=True)
                raise OSError("the app couldn't be kept")
            self.times[job["id"]] = one.seconds()
            if job["kind"] == "render":
                self._count(job, -1)
                return
        elif one.timed_out or not answers.blames_code(log):
            return self._failed(job, "It took over 30 minutes." if one.timed_out else "The build stopped oddly.")
        self.failures = 0
        self._answer(job, lambda to: answers.compiled(to, job, passed, log, {"compile": one.seconds()}, self.xcode))

    def _drawn(self, item):
        job, works = item["job"], item["works"]
        for number in range(1, len(works) + 1):
            shutil.rmtree(self.folder.at("tmp", f"{job['id']}-{number}"), ignore_errors=True)
        took = max(one.seconds() for one in works)
        bad = [one for one in works if one.process.returncode != 0]
        self.say(f"{job['id']}: pictures {'failed' if bad else 'done'} in {took} s")
        if bad:
            return self._failed(job, "It took over 30 minutes." if bad[0].timed_out else "The pictures stopped early.")
        blocked = [one.settings["UDID"] for one, out in zip(works, item["outs"]) if self._took_no_taps(out)]
        for udid in blocked:
            self.say(f"{job['id']}: its simulator takes no taps any more, so it gets a new one")
            self.sims.replace(udid)
        if blocked and self.folder.read("tries.json", {}).get(job["id"], 0) < TRIES:
            return self._failed(job, "The simulator took no taps any more.")
        self.failures = 0
        self.took.add("render", took)
        seconds = {"compile": self.times.get(job["id"], 0), "pictures": took}
        self._answer(job, lambda to: answers.gathered(to, job, item["outs"], item["lines"], seconds))

    @staticmethod
    def _took_no_taps(out):
        """AXe shuts a simulator's input for good when a tap was cut off half-way, as on a crowded Mac."""
        for place, _, files in os.walk(out):
            if "steps.txt" in files:
                with open(os.path.join(place, "steps.txt"), errors="replace") as file:
                    if "input is quarantined" in file.read():
                        return True
        return False

    def _failed(self, job, why):
        """This Mac's fault. The job has another try if it has one left."""
        self.times[job["id"]] = why
        self.failures += 1
        if self.failures >= FAILURES:
            self.paused = f"{self.failures} jobs in a row failed because of the Mac"
            self.say(f"paused: {self.paused}")

    # Answers wait on disk until GitHub has them.
    def _refuse(self, job, why):
        self.say(f"{job['id']}: {why}")
        self._answer(job, lambda to: answers.refused(to, job, why))

    def _answer(self, job, make):
        fresh = self.folder.at("tmp", "answer-" + job["id"])
        shutil.rmtree(fresh, ignore_errors=True)
        make(fresh)
        answers.scrub(fresh, self.folder.root)
        word = {"render": "Renders", "test": "Tests"}.get(job["kind"], "Compile")
        subject = f"{word} of {job['commit'][:7]} (job {job['id']})"
        waiting = self.folder.read("answers.json", {})
        final = self.folder.at("answers", job["id"])
        shutil.rmtree(final, ignore_errors=True)
        os.replace(fresh, final)
        waiting[job["id"]] = [answers.place(job), subject]
        self.folder.write("answers.json", waiting)
        self._outside(self._send)

    def _pending(self):
        return set(self.folder.read("answers.json", {}))

    def _send(self):
        for job_id, (branch, subject) in sorted(self.folder.read("answers.json", {}).items()):
            self.post.push(self.folder.at("answers", job_id), branch, subject)
            self._finish(job_id)
            left = self.folder.read("answers.json", {})
            left.pop(job_id, None)
            self.folder.write("answers.json", left)
            shutil.rmtree(self.folder.at("answers", job_id), ignore_errors=True)
            self.say(f"{job_id}: answered on {branch}")

    def _finish(self, job_id):
        self.folder.write("done.json", sorted(self.answered | {job_id}))
        self.answered.add(job_id)

    # Notes to itself and to those who ask.
    def minutes(self):
        return self.took.minutes(self.waiting() + [i["job"] for i in (self.building, self.drawing) if i])

    def _count(self, job, by):
        tries = self.folder.read("tries.json", {})
        tries[job["id"]] = max(0, tries.get(job["id"], 0) + by)
        self.folder.write("tries.json", tries)

    def _mark(self):
        works = [one for item in (self.building, self.drawing) if item for one in item["works"]]
        self.folder.write("running.json", [one.mark() for one in works])

    def state(self):
        if self.stopping:
            return "stopping"
        return "paused" if self.paused else f"resting: {self.why}" if self.why else "working"

    def _tell(self, state=None):
        state = state or self.state()
        if state == self.last_state and self.clock() - self.told < HERE:
            return
        to = self.folder.at("tmp", "here")
        os.makedirs(to, exist_ok=True)
        at = datetime.datetime.fromtimestamp(self.clock(), datetime.timezone.utc)
        with open(os.path.join(to, "here.txt"), "w") as file:
            file.write(f"at: {at:%Y-%m-%dT%H:%M:%SZ}\nstate: {state}\nwaiting: {len(self.waiting())}\n"
                       f"minutes: {self.minutes()}\n"
                       f"xcode: {self.xcode}\nios: {self.sims.ios}\n")
        self.post.push(to, "renders/mac-here", f"Mac: {state}")
        self.told, self.last_state = self.clock(), state

    def _rest(self):
        # A simulator holds several GB and starts in half a minute, so it stays only for pictures to come.
        coming = any(job["kind"] == "render" for job in self.waiting()) or (
            self.building and self.building["job"]["kind"] == "render")
        if self.worked and not self.drawing and (self.why or not coming):
            self.worked = 0
            self.sims.rest()
        if self.clock() - self.tidied > 600:
            self.tidied = self.clock()
            busy = [item["job"][key] for item in (self.building, self.drawing) if item for key in ("id", "commit")]
            guest.tidy(self.folder, busy)
