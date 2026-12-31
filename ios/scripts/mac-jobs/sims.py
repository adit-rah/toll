"""This program's own simulators, `dusk-1`, `dusk-2` and so on. It touches no other."""
import json
import subprocess


def simctl(*arguments, timeout=120):
    return subprocess.run(["/usr/bin/xcrun", "simctl", *arguments], capture_output=True, text=True, timeout=timeout)


class Sims:
    def __init__(self, ios):
        self.ios = ios

    def _known(self):
        return json.loads(simctl("list", "-j", "devices", "runtimes").stdout)

    def take(self, count, device=""):
        """The numbers of that many simulators of one kind, made if they aren't there. None: no such kind."""
        known = self._known()
        runtime = next((r for r in known["runtimes"] if r["version"] == self.ios and r["isAvailable"]), None)
        if not runtime:
            raise OSError(f"no iOS {self.ios} simulator here")
        kinds = {t["name"]: t["identifier"] for t in runtime["supportedDeviceTypes"]}
        kind = kinds.get(device or "iPhone 17")
        if not kind:
            return None
        there = {d["name"]: d["udid"] for d in known["devices"].get(runtime["identifier"], [])}
        taken = []
        for number in range(1, count + 1):
            name = f"dusk-{number}" + (f" {device}" if device and device != "iPhone 17" else "")
            if name not in there:
                made = simctl("create", name, kind, runtime["identifier"])
                if made.returncode != 0:
                    raise OSError(made.stderr.strip()[-200:])
                there[name] = made.stdout.strip()
            taken.append(there[name])
        return taken

    @staticmethod
    def _ours(name):
        first = name.split(" ")[0]
        return first[:5] == "dusk-" and first[5:].isdigit()

    def replace(self, udid):
        """Deletes one of this program's own. The next job that wants its kind gets a new one."""
        for group in self._known()["devices"].values():
            for device in group:
                if device["udid"] == udid and self._ours(device["name"]):
                    simctl("shutdown", udid)
                    simctl("delete", udid)

    def rest(self, keep=()):
        """Shuts down this program's own, except those to keep warm."""
        for group in self._known()["devices"].values():
            for device in group:
                if self._ours(device["name"]):
                    if device["state"] == "Booted" and device["udid"] not in keep:
                        simctl("shutdown", device["udid"])
