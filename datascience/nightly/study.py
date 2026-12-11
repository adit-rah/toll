"""Runs the nightly prediction and its baselines over the simulator's worlds and writes the scores.

    uv run python -m nightly.study tune --people 1000 --seed 1 --out tune.json
    uv run python -m nightly.study final --people 2000 --seed 2 --out final.json

`tune` picks the filter's two numbers (how far the usual time moves in a night, where a surprise is
clipped) and the weekly wander tried on the model, by mean error over the worlds without stresses on
one seed. `final` scores every method on a fresh seed with the chosen numbers, the stresses included.
"""

from __future__ import annotations

import argparse
import itertools
import json
import time
from concurrent.futures import ProcessPoolExecutor
from dataclasses import asdict, replace
from pathlib import Path

import numpy as np

from dusk_model import artifact
from dusk_model import model as v2
from dusk_model.artifact import Params
from export.versions import SHIPPED
from sim.profiles import PROFILES

from . import filter as nightly
from .evaluate import phi_of, run, summarize
from .worlds import STRESSES, nights_for

ARTIFACT = Path(__file__).resolve().parent.parent / "artifacts" / f"{SHIPPED.VERSION}.json"
BASE_WORLDS = ["null", "null+wander", "null+drift", *(f"null+{p}" for p in PROFILES)]
STRESSED = [f"{w}/{s}" for w in ("null", "null+l45-r0.6") for s in STRESSES]
LEVEL_SDS = (0.0, 2.0, 4.0, 6.0, 8.0, 12.0, 16.0)
CLIPS = (1.5, 2.0, 2.5, 3.0, 100.0)
WEEK_SDS = (10.0, 20.0, 30.0, 45.0)
CHOSEN = nightly.Config()


def params() -> Params:
    return Params.from_artifact(artifact.load(ARTIFACT))


def _filter_mae(job) -> dict:
    name, people, seed, configs = job
    p = params()
    n = nights_for(name, people, seed)
    out = {}
    for config in configs:
        state = nightly.State.prior(p, config, people)
        err, inside = [], []
        for t in range(n.shape[1]):
            phi = phi_of(n, t)
            day = np.full(people, n.first_day + t, dtype=np.int64)
            usable = n.usable[:, t]
            y = np.where(usable, n.y[:, t], 0.0)
            m, ranges = nightly.predict(state, phi, day, p, config, (0.8,))
            lo, hi = ranges[0.8]
            err.append(np.abs(m - y)[usable])
            inside.append(((lo <= y) & (y <= hi))[usable])
            nightly.update(state, phi, y, day, usable, p, config)
        out[f"{config.level_sd:g}/{config.clip:g}"] = {
            "mae": float(np.concatenate(err).mean()),
            "inside_80": float(np.concatenate(inside).mean()),
        }
    return {"world": name, "filter": out}


def _wander_mae(job) -> dict:
    name, people, seed = job
    p = params()
    n = nights_for(name, people, seed)
    out = {}
    for sd in WEEK_SDS:
        q = replace(p, intercept_week_sd=sd)
        state = v2.prior_state(q, people)
        err = []
        for t in range(n.shape[1]):
            phi = phi_of(n, t)
            usable = n.usable[:, t]
            y = np.where(usable, n.y[:, t], 0.0)
            m, _ = v2.predict(state, phi, q)
            err.append(np.abs(m - y)[usable])
            v2.update(state, phi, y, usable, q, week=np.full(people, (n.first_day + t) // 7))
        out[f"{sd:g}"] = float(np.concatenate(err).mean())
    return {"world": name, "week_sd": out}


def tune(people: int, seed: int, workers: int) -> dict:
    configs = [replace(CHOSEN, level_sd=a, clip=b) for a, b in itertools.product(LEVEL_SDS, CLIPS)]
    with ProcessPoolExecutor(workers) as pool:
        filt = list(pool.map(_filter_mae, [(w, people, seed, configs) for w in BASE_WORLDS]))
        wand = list(pool.map(_wander_mae, [(w, people, seed) for w in BASE_WORLDS]))
    keys = list(filt[0]["filter"])
    mean = {k: float(np.mean([r["filter"][k]["mae"] for r in filt])) for k in keys}
    wmean = {k: float(np.mean([r["week_sd"][k] for r in wand])) for k in wand[0]["week_sd"]}
    return {
        "people": people,
        "seed": seed,
        "filter_mean_mae": mean,
        "filter_best": min(mean, key=mean.get),
        "week_sd_mean_mae": wmean,
        "week_sd_best": min(wmean, key=wmean.get),
        "worlds": {r["world"]: {"filter": r["filter"], "week_sd": w["week_sd"]} for r, w in zip(filt, wand)},
    }


def _final(job) -> tuple[str, dict]:
    name, people, seed, config, week_sd = job
    n = nights_for(name, people, seed)
    return name, summarize(n, run(n, params(), config, week_sd=week_sd))


def final(people: int, seed: int, workers: int, config: nightly.Config, week_sd: float) -> dict:
    worlds = BASE_WORLDS + STRESSED
    with ProcessPoolExecutor(workers) as pool:
        got = dict(pool.map(_final, [(w, people, seed, config, week_sd) for w in worlds]))
    return {"people": people, "seed": seed, "config": asdict(config), "week_sd": week_sd, "worlds": got}


def table(report: dict, subset: str = "all", methods=("nightly", "model_v2", "model_v2_weekly_wander",
                                                       "median_14", "median_kind", "last_night")) -> str:
    rows = [f"{'world':34s} " + " ".join(f"{m[:14]:>14s}" for m in methods)]
    for world, s in report["worlds"].items():
        if subset not in s:
            continue
        cells = [f"{s[subset][m]['mae']:6.1f} ({s[subset][m]['inside_80']:.2f})" for m in methods]
        rows.append(f"{world:34s} " + " ".join(f"{c:>14s}" for c in cells))
    return "\n".join(rows)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("what", choices=["tune", "final"])
    ap.add_argument("--people", type=int, default=2000)
    ap.add_argument("--seed", type=int, default=2)
    ap.add_argument("--workers", type=int, default=4)
    ap.add_argument("--level-sd", type=float, default=CHOSEN.level_sd)
    ap.add_argument("--clip", type=float, default=CHOSEN.clip)
    ap.add_argument("--week-sd", type=float, default=30.0)
    ap.add_argument("--out", type=Path, required=True)
    args = ap.parse_args()
    started = time.time()
    if args.what == "tune":
        report = tune(args.people, args.seed, args.workers)
        print("filter (level_sd/clip):", report["filter_best"], "weekly wander:", report["week_sd_best"])
    else:
        config = replace(CHOSEN, level_sd=args.level_sd, clip=args.clip)
        report = final(args.people, args.seed, args.workers, config, args.week_sd)
        print("MAE in minutes (share inside the 80% range), all scored nights")
        print(table(report))
    report["seconds"] = round(time.time() - started, 1)
    args.out.write_text(json.dumps(report, indent=2) + "\n")


if __name__ == "__main__":
    main()
