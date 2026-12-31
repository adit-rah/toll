"""The rules, on a pretend GitHub: a bare repository in a folder. No Xcode, no simulator, no network."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import unittest

HERE = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import answers  # noqa: E402
import box  # noqa: E402
import guest  # noqa: E402
import tested  # noqa: E402
import work  # noqa: E402
from disk import Folder  # noqa: E402
from post import Post, Unreachable  # noqa: E402
from shift import Shift  # noqa: E402

ASK = os.path.join(HERE, "..", "ask-mac.sh")
RENDER = 'ALL="one two three"\n'


def git(where, *arguments):
    who = ["-c", "user.name=t", "-c", "user.email=t@example.com"]
    done = subprocess.run(["git", "-C", where, *who, *arguments], capture_output=True, text=True)
    if done.returncode:
        raise AssertionError(done.stderr)
    return done.stdout.strip()


class FakeWork:
    """Stands where a contained process would. `plan` says how each ends: a status, or None for never."""
    plan, started, log_says, skips, steps = [], [], "", 0, []

    def __init__(self, folder, tree, out, log, simulator, settings, **_):
        self.log, self.simulator = log, simulator
        self.settings, self.out, self.tree, self.timed_out = settings, out, tree, False
        self.process = type("P", (), {"returncode": None})()
        self.ends = FakeWork.plan.pop(0) if FakeWork.plan else 0
        FakeWork.started.append(self)

    def status(self):
        if self.ends is None:
            return None
        self.process.returncode = self.ends
        shutil.rmtree(self.out, ignore_errors=True)
        os.makedirs(self.out)
        if "PACKAGE" in self.settings:
            with open(self.log, "w") as file:
                file.write(FakeWork.log_says.replace("TREE", self.tree))
        elif "BUILD_ONLY" in self.settings:
            app = os.path.join(self.tree, "build/render-derived/Build/Products/Debug-iphonesimulator/Toll.app")
            os.makedirs(app, exist_ok=True)
            with open(os.path.join(self.tree, "build/render-derived.log"), "w") as file:
                file.write(FakeWork.log_says.replace("TREE", self.tree))
        elif self.ends == 0:
            lines, variants = self.settings["SCENARIOS"].split("\n"), self.settings["VARIANTS"].split()
            for variant in variants:
                for line in lines[FakeWork.skips:]:
                    os.makedirs(os.path.join(self.out, variant, line))
                    open(os.path.join(self.out, variant, line, "screen.png"), "w").close()
            if FakeWork.steps:
                with open(os.path.join(self.out, variants[0], "steps.txt"), "w") as file:
                    file.write(FakeWork.steps.pop(0))
            with open(os.path.join(self.out, "README.md"), "w") as file:
                file.write("# Renders\n\nCommit.\n\n| Scenario |" + "".join(f" {v} |" for v in variants) + "\n|---|---|\n")
                file.write("".join(f"| `{line}` | picture |\n" for line in lines))
            with open(os.path.join(self.out, "timings.txt"), "w") as file:
                file.write("".join(f"light/{line}: 1 s\n" for line in lines) + "total boot: 1 s\n")
        return self.ends

    def seconds(self):
        return 7

    def end(self):
        self.ends = -15

    def mark(self):
        return [0, ""]


class FakeSims:
    ios = "27.2"

    def take(self, count, device=""):
        return None if device == "iPhone 1" else [f"U{n}" for n in range(count)]

    rests = 0

    def __init__(self):
        self.replaced = []

    def replace(self, udid):
        self.replaced.append(udid)

    def rest(self, keep=()):
        self.rests += 1


class Rules(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp(dir=os.environ.get("TMPDIR"))
        self.addCleanup(shutil.rmtree, self.root, True)
        self.remote, self.asker = os.path.join(self.root, "hub.git"), os.path.join(self.root, "asker")
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", self.remote], check=True)
        subprocess.run(["git", "clone", "-q", self.remote, self.asker], check=True, capture_output=True)
        os.makedirs(os.path.join(self.asker, "ios/scripts"))
        shutil.copy(ASK, os.path.join(self.asker, "ios/scripts/ask-mac.sh"))
        with open(os.path.join(self.asker, "ios/scripts/render.sh"), "w") as file:
            file.write(RENDER)
        self.first = self.commit("claude/a")
        self.folder = Folder(os.path.join(self.root, "mac"))
        subprocess.run(["git", "clone", "-q", self.remote, self.folder.at("repo")], check=True, capture_output=True)
        FakeWork.plan, FakeWork.started, FakeWork.log_says = [], [], ""
        self.now, self.said, self.rest, self.tight = 1_800_000_000.0, [], None, False
        self.mac = self.new_mac()

    def commit(self, branch):
        git(self.asker, "checkout", "-q", "-B", branch)
        git(self.asker, "add", "-A")
        git(self.asker, "commit", "-q", "--allow-empty", "-m", "x")
        git(self.asker, "push", "-q", "-f", "origin", branch)
        return git(self.asker, "rev-parse", "HEAD")

    def new_mac(self, simulators=1):
        post = Post(self.folder.at("repo"), self.remote, self.folder.at("tmp"), sign_in=False)
        return Shift(self.folder, post, FakeSims(), "Xcode", simulators, self.said.append, lambda: self.now,
                     lambda: self.rest, FakeWork, lambda: self.tight)

    def turns(self, count=4, mac=None):
        for _ in range(count):
            self.now += 20
            (mac or self.mac).tick()

    def ask(self, kind="compile", branch="claude/a", raw=None, number=[0], **more):
        number[0] += 1
        job_id = f"20260101T{number[0]:06d}Z-0000000a"
        text = raw or json.dumps({"kind": kind, "branch": branch, "commit": self.first, **more})
        work = os.path.join(self.root, "box")
        if not os.path.isdir(work):
            subprocess.run(["git", "init", "-q", "-b", "jobs", work], check=True)
        os.makedirs(os.path.join(work, "jobs"), exist_ok=True)
        with open(os.path.join(work, "jobs", job_id + ".json"), "w") as file:
            file.write(text)
        git(work, "add", "-A")
        git(work, "commit", "-qm", job_id)
        git(work, "push", "-q", self.remote, "HEAD:refs/heads/mac/jobs")
        return job_id

    def answer(self, branch, name="README.md"):
        done = subprocess.run(["git", "-C", self.remote, "show", f"refs/heads/{branch}:{name}"],
                              capture_output=True, text=True)
        return done.stdout if done.returncode == 0 else None

    def kinds(self):
        return ["test" if "PACKAGE" in one.settings else "build" if "BUILD_ONLY" in one.settings else "pictures" for one in FakeWork.started]

    def test_a_compile_is_answered_once(self):
        job = self.ask()
        self.turns()
        self.assertIn("Passed", self.answer("renders/mac-compile/claude/a"))
        self.assertIn(job, git(self.remote, "log", "-1", "--format=%s", "renders/mac-compile/claude/a"))
        self.turns()
        self.turns(mac=self.new_mac())
        self.assertEqual(self.kinds(), ["build"])

    def test_a_broken_commit_is_answered_with_its_errors_and_no_paths(self):
        FakeWork.plan, FakeWork.log_says = [65], "TREE/ios/A.swift:3:4: error: wrong\n  | `- note: here\n"
        self.ask()
        self.turns()
        said = self.answer("renders/mac-compile/claude/a")
        self.assertIn("\nios/A.swift:3:4: error: wrong", said)
        self.assertNotIn(self.root, said)
        self.assertEqual(self.kinds(), ["build"])

    def test_pictures_after_a_compile_dont_build_again_and_are_shared_out(self):
        self.mac = self.new_mac(simulators=2)
        self.ask()
        self.ask("render", variants="light ax5")
        self.turns(6)
        self.assertEqual(self.kinds(), ["build", "pictures", "pictures"])
        said = self.answer("renders/mac/claude/a")
        self.assertEqual([said.count(f"| `{x}` |") for x in ("one", "two", "three")], [1, 1, 1])
        self.assertLess(said.index("`one`"), said.index("`two`"))
        self.assertIsNotNone(self.answer("renders/mac/claude/a", "ax5/three/screen.png"))

    def test_a_picture_job_with_a_page_missing_is_never_answered_as_done(self):
        FakeWork.skips = 1
        self.addCleanup(setattr, FakeWork, "skips", 0)
        self.ask("render")
        self.turns(10)
        self.assertEqual(self.kinds(), ["build", "pictures", "pictures"])
        self.assertIn("couldn't finish", self.answer("renders/mac/claude/a"))

    def test_compiles_come_first_and_a_newer_job_replaces_a_waiting_one(self):
        self.ask("render")
        old = self.ask()
        new = self.ask()
        self.turns(8)
        self.assertEqual(self.kinds(), ["build", "pictures"])
        subject = git(self.remote, "log", "-1", "--format=%s", "renders/mac-compile/claude/a")
        self.assertIn(new, subject)
        self.assertTrue(any(old in line and "replaced" in line for line in self.said))

    def test_a_crash_in_the_middle_starts_again_and_twice_is_the_end(self):
        FakeWork.plan = [None, None, 0]
        self.ask()
        self.turns()
        second = self.new_mac()
        self.turns(mac=second)
        self.assertEqual(len(FakeWork.started), 2)
        self.turns(mac=self.new_mac())
        self.assertEqual(len(FakeWork.started), 2)
        self.assertIn("couldn't finish", self.answer("renders/mac-compile/claude/a"))

    def test_an_answer_survives_a_crash_before_it_is_sent(self):
        self.ask()
        self.mac.post.push = self.down
        self.turns()
        self.assertIsNone(self.answer("renders/mac-compile/claude/a"))
        self.turns(mac=self.new_mac())
        self.assertIn("Passed", self.answer("renders/mac-compile/claude/a"))
        self.assertEqual(len(FakeWork.started), 1)

    @staticmethod
    def down(*_):
        raise Unreachable("no network")

    def test_no_network_loses_nothing(self):
        self.ask()
        os.rename(self.remote, self.remote + ".away")
        self.turns()
        self.assertEqual(FakeWork.started, [])
        os.rename(self.remote + ".away", self.remote)
        self.turns()
        self.assertIn("Passed", self.answer("renders/mac-compile/claude/a"))

    def test_a_full_disk_starts_nothing_and_loses_nothing(self):
        self.ask()
        write = self.folder.write
        self.folder.write = lambda *_: (_ for _ in ()).throw(OSError(28, "No space left on device"))
        self.turns(1)
        self.assertEqual(FakeWork.started, [])
        self.folder.write = write
        self.mac.paused = None
        self.turns()
        self.assertIn("Passed", self.answer("renders/mac-compile/claude/a"))

    def test_stop_finishes_the_job_and_stop_now_leaves_it_for_later(self):
        FakeWork.plan = [None]
        self.ask()
        self.turns(2)
        self.mac.stop()
        self.turns(2)
        self.assertFalse(self.mac.finished())
        FakeWork.started[0].ends = 0
        self.turns(2)
        self.assertTrue(self.mac.finished())
        self.mac.goodbye()
        self.assertIn("Passed", self.answer("renders/mac-compile/claude/a"))
        self.assertIn("state: away", self.answer("renders/mac-here", "here.txt"))
        FakeWork.plan = [None]
        self.ask()
        again = self.new_mac()
        self.turns(2, again)
        again.stop(now=True)
        self.assertTrue(again.finished())
        self.assertEqual(max(self.folder.read("tries.json", {}).values()), 1)
        self.turns(4, self.new_mac())
        self.assertEqual(len(FakeWork.started), 3)

    def test_a_commit_on_no_branch_is_refused(self):
        git(self.asker, "commit", "-q", "--allow-empty", "-m", "not pushed")
        self.ask(commit=git(self.asker, "rev-parse", "HEAD"))
        self.ask(branch="claude/none")
        self.turns()
        self.assertEqual(FakeWork.started, [])
        self.assertIn("isn't on the branch", self.answer("renders/mac-compile/claude/a"))
        self.assertIn("isn't on the branch", self.answer("renders/mac-compile/claude/none"))

    def test_rubbish_harms_nothing(self):
        for raw in ("", "{", "[]", "[" * 9000, "null", '{"kind": "compile", "branch": "../../main"}',
                    '{"kind": "compile", "branch": "-x"}', '{"kind": "rm", "branch": "claude/a"}',
                    '{"kind": "compile", "branch": "renders/x", "commit": "%s"}' % ("a" * 40), "x" * 30000):
            self.ask(raw=raw or " ")
        self.ask("render", device="iPhone 1")
        self.ask(branch="claude/b", commit="HEAD")
        self.turns(8)
        self.assertEqual(self.kinds(), ["build"])
        self.assertIn("40 characters", self.answer("renders/mac-compile/claude/b"))
        self.assertIn("no `iPhone 1`", self.answer("renders/mac/claude/a"))

    def test_the_macs_own_fault_is_tried_twice_and_three_in_a_row_pause_it(self):
        FakeWork.plan, FakeWork.log_says = [70, 70, 70, 70], "xcodebuild: error: something odd"
        self.ask()
        self.turns(6)
        self.assertEqual(len(FakeWork.started), 2)
        self.assertIn("couldn't finish", self.answer("renders/mac-compile/claude/a"))
        self.ask()
        self.turns(6)
        self.assertEqual(len(FakeWork.started), 3)
        self.assertIn("in a row", self.mac.paused)

    def test_it_rests_on_battery_when_hot_and_when_the_disk_is_full(self):
        self.rest = "on battery"
        self.ask()
        self.turns()
        self.assertEqual(FakeWork.started, [])
        self.assertIn("resting: on battery", self.answer("renders/mac-here", "here.txt"))
        cool = "Note: No thermal warning level has been recorded\n"
        look = lambda **now: guest.why_not("/", **{"power": "'AC Power'", "therm": cool, "free": 10**12,
                                                  "swap": "total = 9000.00M  used = 8000.00M", "pressure": "1", **now})
        self.assertIsNone(look())
        self.assertEqual(look(power="Now drawing from 'Battery Power'"), "on battery")
        self.assertEqual(look(free=24 * 10**9), "less than 25 GB free")
        self.assertIsNone(look(pressure="2"))
        self.assertTrue(guest.tight("2"))
        self.assertFalse(guest.tight("1"))
        self.assertEqual(look(pressure="4"), "short of memory")
        self.assertEqual(look(swap="total = 24000.00M  used = 23000.00M"), "short of memory")
        self.assertEqual(look(therm="CPU_Speed_Limit \t= 60\n"), "too hot")

    def test_a_tight_mac_still_compiles_beside_pictures_with_fewer_cores(self):
        FakeWork.plan = [0, None]
        self.ask("render")
        self.turns(4)
        self.tight = True
        self.ask()
        self.turns(3)
        self.assertEqual(self.kinds(), ["build", "pictures", "build"])
        self.assertNotIn("-jobs", FakeWork.started[0].settings["XCODEBUILD_ARGS"])
        self.assertIn("-jobs 4", FakeWork.started[2].settings["XCODEBUILD_ARGS"])
        self.assertEqual(self.mac.sims.rests, 0)
        FakeWork.started[1].ends = 0
        self.turns(3)
        self.assertEqual(self.mac.sims.rests, 1)

    def test_the_estimate_grows_with_the_line(self):
        self.assertEqual(self.mac.minutes(), 0)
        self.rest = "on battery"
        self.ask("render")
        self.turns(1)
        self.assertEqual(self.mac.minutes(), 3)

    def with_packages(self):
        for name in ("Lock", "Look"):
            os.makedirs(os.path.join(self.asker, "ios/Packages", name, "Tests"))
            open(os.path.join(self.asker, "ios/Packages", name, "Tests/A.swift"), "w").close()
        self.first = self.commit("claude/a")

    def test_a_test_job_is_answered_with_what_failed(self):
        self.with_packages()
        FakeWork.plan = [1]
        FakeWork.log_says = ("[1/2] Building\n✔ Test fine() passed\n✘ Test bad() recorded an issue at TREE/ios/A.swift:3\n"
                             "seed 7 in /Users/x/y and /Applications/Z.app\n✔ Test other() passed\n"
                             "✘ Test run with 3 tests in 1 suite failed after 1 second\n")
        self.ask("test", package="Lock", filter="A/b C")
        self.turns()
        said = self.answer("renders/mac-test/Lock/claude/a")
        self.assertIn("Failed. Tests failed.", said)
        self.assertIn("issue at ios/A.swift:3\nseed 7 in (elsewhere) and (elsewhere)\n", said)
        self.assertNotIn("fine()", said)
        self.assertEqual(self.answer("renders/mac-test/Lock/claude/a", "result.txt"), "failed\n")
        one = FakeWork.started[0]
        self.assertFalse(one.simulator)
        self.assertEqual(one.settings["FILTER"], "A/b C")

    def test_tests_go_between_compiles_and_pictures_and_each_package_is_answered(self):
        self.with_packages()
        FakeWork.log_says = "Test run with 1 test in 1 suite passed\n"
        self.ask("render")
        self.ask("test", package="Lock")
        self.ask("test", package="Look")
        self.turns(9)
        self.assertEqual(self.kinds()[:2], ["test", "build"])
        self.assertEqual(sorted(self.kinds()[2:]), ["pictures", "test"])
        self.ask("test", package="Lock")
        self.ask()
        self.turns(6)
        self.assertEqual(self.kinds()[4:], ["build", "test"])
        for package in ("Lock", "Look"):
            self.assertIn("1 tests passed", self.answer(f"renders/mac-test/{package}/claude/a"))

    def test_a_test_waits_for_pictures_when_memory_is_tight(self):
        self.with_packages()
        FakeWork.plan, FakeWork.log_says, self.tight = [0, None], "Test run with 1 test passed\n", True
        self.ask("render")
        self.turns(4)
        self.ask("test", package="Lock")
        self.turns(3)
        self.assertEqual(self.kinds(), ["build", "pictures"])
        self.tight = False
        self.turns(2)
        self.assertEqual(self.kinds(), ["build", "pictures", "test"])

    def test_a_test_that_ran_nothing_or_too_long_has_failed(self):
        self.assertFalse(tested.verdict("Test run with 0 tests passed", 0, False, 7)[0])
        self.assertFalse(tested.verdict("", 0, False, 7)[0])
        self.assertIn("7 minutes", tested.verdict("", -15, True, 7)[1])
        self.assertIsNone(tested.verdict("No space left on device", 1, False, 7))
        self.assertTrue(tested.verdict("Test run with 2 tests passed", 0, False, 7)[0])

    def test_bold_is_drawn_only_where_render_knows_it(self):
        self.ask("render", variants="light bold")
        self.turns(5)
        self.assertIn("no bold", self.answer("renders/mac/claude/a"))
        with open(os.path.join(self.asker, "ios/scripts/render.sh"), "a") as file:
            file.write("# bold\n")
        self.first = self.commit("claude/a")
        self.ask("render", variants="bold-ax5")
        self.turns(5)
        self.assertIsNotNone(self.answer("renders/mac/claude/a", "bold-ax5/one/screen.png"))
        self.ask("render", variants="light;ls")
        self.turns(2)
        self.assertIn("variants are", self.answer("renders/mac/claude/a"))

    def test_a_set_is_drawn_on_the_simulator_the_job_was_given(self):
        os.makedirs(os.path.join(self.root, "ios/scripts"), exist_ok=True)
        with open(os.path.join(self.root, "ios/scripts/one-look.txt"), "w") as file:
            file.write("# Set\n\nplan\nbig tonight+2015\nview tonight+sea\nhealth: tap --label \"A\"\n")
        lines = lambda device, variants="light", name="one-look": Shift._set(  # noqa: E731
            self.root, name, {"device": device, "variants": variants})
        health = 'health: tap --label "A"'
        self.assertEqual(lines("iPhone 15"), ["plan", "tonight+2015", "tonight+sea", health])
        self.assertEqual(lines(""), ["plan", "tonight+2015", "tonight+sea", health])
        self.assertEqual(lines("iPhone SE (3rd generation)"), ["plan", "tonight+2015", health])
        self.assertEqual(lines("iPhone 15", "ax5"), ["tonight+2015"])
        self.assertIsNone(lines("iPhone 15", name="new-page-plan"))
        self.assertIsNone(lines("iPhone 15", name="../one-look"))

    def test_a_stuck_test_is_ended_though_swift_gave_it_a_group_of_its_own(self):
        tree = os.path.join(self.root, "slot")
        # As Swift does: its own group, and the parent waits for it.
        code = "import subprocess, sys; subprocess.run(['/bin/sh', '-c', 'sleep 60; :', 'x', '--test-bundle-path', sys.argv[1] + '/build/T'], start_new_session=True)"
        parent = subprocess.Popen([sys.executable, "-c", code, tree], start_new_session=True)
        self.addCleanup(lambda: (parent.poll() is None and parent.kill(), parent.wait()))
        import time
        until = time.time() + 10
        while not work.end_tests(tree) and time.time() < until:
            time.sleep(0.1)
        self.assertEqual(parent.wait(10), 0)
        self.assertEqual(work.end_tests(tree), [])
        self.assertIn("`b()`", tested.verdict("◇ Test b() started.\n", -15, True, 7)[1])

    def test_a_link_failure_names_what_is_missing(self):
        log = "[1/2] Linking\nUndefined symbols for architecture arm64:\n  \"type metadata accessor for A.B\", referenced from:\nld: x\n"
        self.assertIn('  "type metadata accessor for A.B", referenced from:', tested.failures(log))

    def test_a_crash_names_the_tests_it_may_have_been(self):
        log = "◇ Test a() started.\n◇ Test b(_:) started.\n✔ Test a() passed after 1 seconds.\nFatal error: x\n"
        self.assertEqual(tested.unfinished(log), ["b(_:)"])

    def test_a_test_job_that_asks_for_more_than_a_package_is_refused(self):
        self.with_packages()
        for package in ("", "../Lock", "-x", "Lock;ls", None, ["Lock"]):
            self.ask("test", package=package)
        self.turns()
        self.assertEqual(FakeWork.started, [])
        for only in ("$(ls)", "a;b", "-x", "a --package-path /", "a|b", "a\nb"):
            self.ask("test", package="Lock", filter=only)
            self.turns()
            self.assertIn("a filter is names", self.answer("renders/mac-test/Lock/claude/a"))
        self.ask("test", package="Nowhere")
        self.turns()
        self.assertIn("no package", self.answer("renders/mac-test/Nowhere/claude/a"))
        self.assertEqual(FakeWork.started, [])

    def test_a_result_cant_steer_git_or_name_anyone(self):
        place = os.path.join(self.root, "result")
        os.makedirs(os.path.join(place, ".git"))
        os.symlink("/etc/passwd", os.path.join(place, "link"))
        with open(os.path.join(place, "log.txt"), "w") as file:
            file.write(os.path.expanduser("~") + "/x and " + self.folder.root + "/slots/build-1/ios/A.swift")
        answers.scrub(place, self.folder.root)
        self.assertEqual(os.listdir(place), ["log.txt"])
        with open(os.path.join(place, "log.txt")) as file:
            self.assertEqual(file.read(), "~/x and ios/A.swift")
        with self.assertRaises(ValueError):
            self.mac.post.push(place, "main", "no")

    def asks(self, *arguments):
        return subprocess.run(["bash", os.path.join(self.asker, "ios/scripts/ask-mac.sh"), *arguments],
                              capture_output=True, text=True)

    def test_a_simulator_that_takes_no_taps_is_replaced_and_the_job_tried_again(self):
        self.addCleanup(FakeWork.steps.clear)
        FakeWork.steps[:] = ["Error: Device input is quarantined; nothing was sent.", "tapped"]
        self.ask("render")
        self.turns(8)
        self.assertEqual(self.mac.sims.replaced, ["U0"])
        self.assertIsNotNone(self.answer("renders/mac/claude/a", "light/one/screen.png"))
        self.assertEqual(self.answer("renders/mac/claude/a", "light/steps.txt"), "tapped")

    def test_the_temporary_folder_of_this_mac_isnt_told(self):
        place = os.path.join(self.root, "told")
        os.makedirs(place)
        with open(os.path.join(place, "steps.txt"), "w") as file:
            file.write("delete /private/var/folders/p4/abc0gn/T/axe/x.json or /var/folders/p4/abc0gn/T/y")
        answers.scrub(place, self.folder.root)
        with open(os.path.join(place, "steps.txt")) as file:
            self.assertEqual(file.read(), "delete (temporary)/T/axe/x.json or (temporary)/T/y")

    def test_asking_says_when_nobody_is_there(self):
        self.assertEqual(self.asks("compile", "claude/a").returncode, 2)

    def test_two_askers_at_once_both_get_in(self):
        import time
        self.now = time.time()
        self.turns(1)
        said = []
        askers = [threading.Thread(target=lambda b=b: said.append(self.asks("compile", b, "--by", "t")))
                  for b in ("claude/a", "claude/a")]
        for one in askers:
            one.start()
        for one in askers:
            one.join()
        self.assertEqual([one.returncode for one in said], [0, 0], [one.stderr for one in said])
        ids = {one.stdout.strip() for one in said}
        self.assertEqual(ids, set(self.mac.post.files()))
        self.assertEqual(len(ids), 2)

    def test_asking_and_waiting_ends_with_the_answer(self):
        import time
        self.now = time.time()
        self.turns(1)
        out = os.path.join(self.root, "got")
        said = []
        asker = threading.Thread(target=lambda: said.append(self.asks("compile", "claude/a", "--wait", out)))
        asker.start()
        until = time.time() + 40
        while asker.is_alive() and time.time() < until:
            self.now = time.time() + 20
            self.mac.looked = 0
            self.mac.tick()
            time.sleep(0.5)
        self.assertEqual(said[0].returncode, 0, said[0].stderr)
        self.assertTrue(os.path.exists(os.path.join(out, "README.md")))

    def test_pages_are_shared_evenly(self):
        lines = ["new-list", "a", "b", "c", "d", "e", "f: tap -x 1 -y 1"]
        piles = box.shares(lines, 2)
        self.assertEqual(sorted(sum(piles, [])), sorted(lines))
        self.assertNotIn("f: tap -x 1 -y 1", next(p for p in piles if "new-list" in p))
        self.assertEqual(box.shares(["a"], 4), [["a"]])


if __name__ == "__main__":
    unittest.main()
