"""The planned bedtime a replay assumes when none is given: what onboarding would have set (D97).

TollCore's `SleepEstimate` fits the usual time of falling asleep from Health: the circular median of
the onsets in the last 28 days, with at least 7 nights, rounded to 5 minutes. Fri and Sat nights are
set apart only with 3 or more of them and of the rest, and when the two medians are 45 minutes or more
apart. A replay reads the first 28 days of the record, as if Dusk had been set up on its first night,
so the plan never looks ahead.
"""

from __future__ import annotations

import math
from datetime import date, datetime, time

LOOKBACK_DAYS = 28
MIN_NIGHTS = 7
MIN_WEEKEND_NIGHTS = 3
WEEKEND_SPLIT_MIN = 45
ROUND_MIN = 5


def circular_median(minutes: list[int], step: int = ROUND_MIN) -> int:
    """Minutes of the day; 11:50 pm and 12:10 am give midnight, not noon (`SleepEstimate.median`)."""
    angles = [m / 1440 * 2 * math.pi for m in minutes]
    mean = math.atan2(sum(map(math.sin, angles)), sum(map(math.cos, angles)))
    anchor = (mean / (2 * math.pi) * 1440 + 1440) % 1440
    offsets = sorted(((m - anchor + 720) % 1440) - 720 for m in minutes)
    k = len(offsets)
    middle = offsets[k // 2] if k % 2 else (offsets[k // 2 - 1] + offsets[k // 2]) / 2
    return int(round((anchor + middle) / step) * step) % 1440


def distance(a: int, b: int) -> int:
    d = abs(a - b) % 1440
    return min(d, 1440 - d)


def _clock(iso: str) -> int:
    t = datetime.fromisoformat(iso)
    return t.hour * 60 + t.minute


def usual(records: list[dict]) -> tuple[time, time]:
    """(weeknight, Fri and Sat) bedtimes from the onsets of the record's first 28 days."""
    first = min(date.fromisoformat(r["night"]) for r in records)
    use = [r for r in records if r.get("sleep_onset")
           and (date.fromisoformat(r["night"]) - first).days < LOOKBACK_DAYS]
    if len(use) < MIN_NIGHTS:
        raise ValueError(f"need {MIN_NIGHTS} nights with sleep in the first {LOOKBACK_DAYS} days")
    every = circular_median([_clock(r["sleep_onset"]) for r in use])
    weekend = [_clock(r["sleep_onset"]) for r in use if r["weekend"]]
    week = [_clock(r["sleep_onset"]) for r in use if not r["weekend"]]
    out = (every, every)
    if len(weekend) >= MIN_WEEKEND_NIGHTS and len(week) >= MIN_WEEKEND_NIGHTS:
        a, b = circular_median(week), circular_median(weekend)
        if distance(a, b) >= WEEKEND_SPLIT_MIN:
            out = (a, b)
    return tuple(time(m // 60, m % 60) for m in out)
