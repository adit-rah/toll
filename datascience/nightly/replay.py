"""The nightly prediction and its baselines on one person's real nights, printed as totals only.

    uv run python -m nightly.replay --health path/to/export.xml --bedtime 23:00 --weekend-bedtime 23:30
    uv run python -m nightly.replay --health path/to/export.xml --bedtime auto
    uv run python -m nightly.replay --records nights.jsonl

With `--bedtime auto` the plan is what onboarding would have set from the record's first 28 days
(`nightly.bedtime`, D97).

Nights are laid on a calendar from the first to the last, so nights without sleep data still count as
time passing. Only totals are printed or written (errors, ranges, the count of nights), never a night,
a date or a time, so the output can be shared without the nights in it. Nothing leaves the laptop.
"""

from __future__ import annotations

import argparse
import json
from datetime import date, time, timedelta
from pathlib import Path

import numpy as np

from dusk_model import artifact
from dusk_model.artifact import Params
from dusk_model.night import features, latest
from dusk_model.timing import day_number
from replay.health import records as health_records

from . import bedtime
from . import filter as nightly
from .evaluate import Nights, run, summarize
from .study import ARTIFACT

FEWEST = 5


def calendar(nights: list[dict], params: Params) -> Nights:
    """One person's records as `Nights`: a column per calendar night, first to last."""
    if not nights:
        raise ValueError("no nights")
    first = min(date.fromisoformat(r["night"]) for r in nights)
    count = max(date.fromisoformat(r["night"]) for r in nights).toordinal() - first.toordinal() + 1
    y = np.full((1, count), np.nan)
    usable = np.zeros((1, count), dtype=bool)
    # Friday and Saturday, as `replay.health` marks them, for nights without a record.
    weekend = np.array([[(first + timedelta(days=t)).weekday() in (4, 5) for t in range(count)]])
    late = np.zeros((1, count), dtype=bool)
    offset = np.zeros((1, count))
    for record in nights:
        t = date.fromisoformat(record["night"]).toordinal() - first.toordinal()
        f = features(record, params)
        weekend[0, t] = f.context.weekend
        late[0, t] = f.context.late
        offset[0, t] = f.offset
        if f.usable:
            y[0, t] = f.y
            usable[0, t] = True
    return Nights(y=y, usable=usable, weekend=weekend, late=late, offset=offset, first_day=day_number(first))


def totals(report: dict, fewest: int = FEWEST) -> dict:
    """The summary without any subset of fewer than `fewest` nights, so no total stands for a night."""
    out = {}
    for subset, methods in report.items():
        if subset.startswith("paired"):
            continue
        out[subset] = {m: r if r["nights"] >= fewest else {"nights": r["nights"]} for m, r in methods.items()}
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    src = ap.add_mutually_exclusive_group(required=True)
    src.add_argument("--health", type=Path, help="export.xml from the Health app")
    src.add_argument("--records", type=Path, help="night records, one JSON object per line")
    ap.add_argument("--bedtime", default="23:00", help="planned bedtime on weeknights, or auto (Health only)")
    ap.add_argument("--weekend-bedtime", default=None, help="Friday and Saturday (default: --bedtime)")
    ap.add_argument("--artifact", type=Path, default=ARTIFACT)
    ap.add_argument("--out", type=Path, default=None, help="write the totals here as JSON")
    args = ap.parse_args()
    params = Params.from_artifact(artifact.load(args.artifact))
    if args.health:
        if args.bedtime == "auto":
            weekday, weekend = bedtime.usual(health_records(args.health, time(23, 0), time(23, 0)))
            print("bedtimes fitted from the first 28 days (D97)" + (", weekends apart" if weekday != weekend else ""))
        else:
            weekday = time.fromisoformat(args.bedtime)
            weekend = time.fromisoformat(args.weekend_bedtime or args.bedtime)
        nights = health_records(args.health, weekday, weekend)
    else:
        nights = latest([json.loads(line) for line in args.records.read_text().splitlines() if line.strip()])
    n = calendar(nights, params)
    report = totals(summarize(n, run(n, params, nightly.Config())))
    if args.out:
        args.out.write_text(json.dumps(report, indent=2) + "\n")
    for subset in ("all", "after_14_to_27", "after_28_to_55", "after_56_or_more", "weekend", "weeknight"):
        rows = report[subset]
        print(subset, f"({rows['nightly']['nights']} nights)")
        for m in ("nightly", "model_v2", "median_14", "median_kind", "last_night"):
            r = rows[m]
            if "mae" in r:
                print(f"  {m:12s} error {r['mae']:6.1f} min, inside 80% {r['inside_80']:.2f}, 80% range {r['width_80']:.0f} min")


if __name__ == "__main__":
    main()
