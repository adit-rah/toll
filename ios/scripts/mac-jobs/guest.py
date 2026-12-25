"""Whether this Mac may take a job just now, and keeping the folder small."""
import os
import re
import shutil
import subprocess

FREE = 25 * 10**9
MOST = 30 * 10**9
# In MB. Past this, everything on the Mac waits for its disk.
MOST_SWAP = 22_000


def _said(*command):
    return subprocess.run(command, capture_output=True, text=True).stdout


def hot(therm):
    """`pmset -g therm` names a limit below 100, or a warning level above 0, only when it's hot."""
    limits = [int(n) for n in re.findall(r"CPU_(?:Speed|Scheduler)_Limit\s*=\s*(\d+)", therm)]
    levels = [int(n) for n in re.findall(r"warning level\D*?(\d+)", therm, re.I)]
    return any(n < 100 for n in limits) or any(n > 0 for n in levels)


def pressure_now():
    """macOS's own word for it: 1 is normal, 2 a warning, 4 critical."""
    return _said("/usr/sbin/sysctl", "-n", "kern.memorystatus_vm_pressure_level").strip()


def tight(pressure=None):
    """One simulator and one build are enough for a warning, so it only means: go easy."""
    return (pressure_now() if pressure is None else pressure) not in ("", "1")


def short_of_memory(swap, pressure):
    sizes = [float(n) for n in re.findall(r"(?:total|used) = ([\d.]+)M", swap)]
    return pressure == "4" or (len(sizes) == 2 and sizes[1] > MOST_SWAP)


def why_not(folder, power=None, therm=None, free=None, swap=None, pressure=None):
    """A reason to start nothing now, or None."""
    if "AC Power" not in (_said("/usr/bin/pmset", "-g", "batt") if power is None else power):
        return "on battery"
    if (shutil.disk_usage(folder).free if free is None else free) < FREE:
        return "less than 25 GB free"
    if hot(_said("/usr/bin/pmset", "-g", "therm") if therm is None else therm):
        return "too hot"
    swap = _said("/usr/sbin/sysctl", "vm.swapusage") if swap is None else swap
    if short_of_memory(swap, pressure_now() if pressure is None else pressure):
        return "short of memory"
    return None


def size(path):
    if not os.path.isdir(path) or os.path.islink(path):
        return os.lstat(path).st_blocks * 512
    said = _said("/usr/bin/du", "-sk", path).split()
    return int(said[0]) * 1024 if said else 0


def tidy(folder, busy, most=MOST):
    """Clears the oldest results, logs and kept apps, then idle build folders, until it fits."""
    total = size(folder.root)
    if total <= most:
        return
    old = [folder.at(kind, name) for kind in ("out", "logs", "apps", "tmp") for name in os.listdir(folder.at(kind))]
    old = [p for p in old if not any(word in p for word in busy)]
    old.sort(key=lambda path: os.lstat(path).st_mtime)
    if not busy:
        old += [folder.at("slots", n, "build") for n in os.listdir(folder.at("slots"))]
    for path in old:
        if total <= most:
            return
        if os.path.lexists(path):
            total -= size(path)
            shutil.rmtree(path) if os.path.isdir(path) and not os.path.islink(path) else os.remove(path)
