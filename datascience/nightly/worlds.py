"""Simulated people's nights for the nightly prediction, with the block at the plan every night.

The worlds are the sleep model's (`sim.run.world`, with `sim.wander`'s background change in the usual
time and its invented profiles), read as `Nights`. On top, stresses a nightly prediction meets:
- **travel**: one trip of 4 to 10 nights away between nights 35 and 70, the time zone changing on the
  night home, and a jet lag of 60 to 180 minutes either way that fades by 40% a night;
- **gap**: three weeks with no sleep data (nights 42 to 62), as when a watch isn't worn;
- **sparse**: half of all nights without sleep data;
- **shift**: the usual time moves 60 minutes later from night 56 and stays (a new job, a new baby).
Each stress tags the nights after it, which `evaluate.summarize` scores apart.
"""

from __future__ import annotations

from datetime import date

import numpy as np

from dusk_model.timing import day_number
from sim.run import World
from sim.wander import make_world

from .evaluate import Nights

NIGHTS = 112
FIRST = date(2026, 1, 5)  # a Monday, as in sim.run
STRESSES = ("travel", "gap", "sparse", "shift")


def from_world(w: World, max_onset: float = 240.0) -> Nights:
    c = w.people.truth
    onset = c[:, 0:1] + c[:, 2:3] * w.weekend + c[:, 3:4] * w.late + w.noise + w.outlier
    measured = np.round((onset + w.measure) * 60.0) / 60.0
    home = ~w.away
    has = ~w.missing
    usable = home & has & ~w.tz_changed & (np.abs(measured) <= max_onset)
    return Nights(
        y=np.where(has, measured, np.nan),
        usable=usable,
        weekend=w.weekend.copy(),
        late=w.late_seen.copy(),
        offset=np.zeros(w.away.shape),
        first_day=day_number(FIRST),
    )


def stressed(w: World, stress: str, seed: int) -> dict[str, np.ndarray]:
    """Changes `w` in place for one stress; returns its tags."""
    count, nights = w.away.shape
    rng = np.random.default_rng([seed, 40, STRESSES.index(stress)])
    tags = {}
    if stress == "travel":
        start = rng.integers(35, 70, count)
        length = rng.integers(4, 11, count)
        lag = rng.uniform(60.0, 180.0, count) * rng.choice([-1.0, 1.0], count)
        after = np.zeros((count, nights), dtype=bool)
        for p in range(count):
            back = start[p] + length[p]
            w.away[p, start[p]:back] = True
            w.tz_changed[p, back] = True
            for k in range(7):
                if back + k < nights:
                    w.noise[p, back + k] += lag[p] * 0.6 ** k
            after[p, back + 1:back + 7] = True
        tags["after_travel"] = after
    elif stress == "gap":
        w.missing[:, 42:63] = True
        after = np.zeros((count, nights), dtype=bool)
        after[:, 63:70] = True
        tags["after_gap"] = after
    elif stress == "sparse":
        w.missing = rng.random((count, nights)) < 0.5
    elif stress == "shift":
        w.noise[:, 56:] += 60.0
        after = np.zeros((count, nights), dtype=bool)
        after[:, 56:63] = True
        tags["after_shift_week_1"] = after
        after2 = np.zeros((count, nights), dtype=bool)
        after2[:, 63:70] = True
        tags["after_shift_week_2"] = after2
    else:
        raise ValueError(f"unknown stress {stress}")
    return tags


def nights_for(name: str, people: int, seed: int, nights: int = NIGHTS) -> Nights:
    """A world by name: a `sim.wander` scenario such as "null", "null+wander" or "null+l45-r0.6", with
    an optional stress after a slash, as in "null+l45-r0.6/travel"."""
    scenario, _, stress = name.partition("/")
    w = make_world(scenario, people, seed, nights)
    tags = stressed(w, stress, seed) if stress else {}
    n = from_world(w)
    n.tags = tags
    return n
