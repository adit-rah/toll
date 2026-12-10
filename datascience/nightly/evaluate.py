"""Rolling-origin, one step ahead: each night is predicted from the nights before it, then learned.

Every method sees the same nights in the same order. A night counts toward the scores when the sleep
model would learn from it (`usable`): Health has an onset, the person was home, the time zone held,
and the onset is within 4 hours of plan. The rest are still time passing.
"""

from __future__ import annotations

from dataclasses import dataclass, field, replace

import numpy as np

from dusk_model import model as v2
from dusk_model.artifact import Params
from dusk_model.insights import normal_quantile

from . import filter as nightly
from .baselines import History, Ranges, predictions

LEVELS = (0.5, 0.8, 0.9)
BUCKETS = ((0, 7), (7, 14), (14, 28), (28, 56), (56, 10_000))  # earlier recorded nights


@dataclass
class Nights:
    """One night per column for each person. `y` is minutes from planned bedtime to Health's onset."""

    y: np.ndarray  # (P, T), NaN where there is none
    usable: np.ndarray  # (P, T) bool
    weekend: np.ndarray
    late: np.ndarray
    offset: np.ndarray  # (P, T) the block's start, minutes from the plan
    first_day: int  # night 0's day number (`dusk_model.timing.day_number`)
    tags: dict[str, np.ndarray] = field(default_factory=dict)  # named subsets of nights to score apart

    @property
    def shape(self) -> tuple[int, int]:
        return self.y.shape


@dataclass
class Scores:
    error: np.ndarray  # (P, T) prediction minus outcome, NaN on nights not scored
    inside: dict[float, np.ndarray]  # level → (P, T) bool
    width: dict[float, np.ndarray]  # level → (P, T)


def phi_of(n: Nights, t: int) -> np.ndarray:
    count = n.shape[0]
    return np.column_stack([np.ones(count), n.offset[:, t] / 30.0, n.weekend[:, t], n.late[:, t]]).astype(float)


def run(n: Nights, params: Params, config: nightly.Config, week_sd: float = 30.0,
        methods: tuple[str, ...] | None = None) -> dict[str, Scores]:
    """Every method's scores on every night. `week_sd` is the intercept wander tried on the model."""
    count, nights = n.shape
    spread = float(np.sqrt(params.noise_sd ** 2 + params.prior_sd[0] ** 2))
    wander = replace(params, intercept_week_sd=week_sd)
    states = {"model_v2": v2.prior_state(params, count), "model_v2_weekly_wander": v2.prior_state(wander, count)}
    filt = nightly.State.prior(params, config, count)
    history = History.empty(count)
    own: dict[str, Ranges] = {}
    out: dict[str, Scores] = {}

    def score(name: str, m: np.ndarray, ranges, t: int, usable: np.ndarray, y: np.ndarray) -> None:
        if methods is not None and name not in methods:
            return
        s = out.get(name)
        if s is None:
            s = out[name] = Scores(
                np.full((count, nights), np.nan),
                {lv: np.zeros((count, nights), dtype=bool) for lv in LEVELS},
                {lv: np.full((count, nights), np.nan) for lv in LEVELS},
            )
        s.error[:, t] = np.where(usable, m - y, np.nan)
        for lv, (lo, hi) in ranges.items():
            s.inside[lv][:, t] = usable & (lo <= y) & (y <= hi)
            s.width[lv][:, t] = np.where(usable, hi - lo, np.nan)

    for t in range(nights):
        phi = phi_of(n, t)
        day = np.full(count, n.first_day + t, dtype=np.int64)
        usable = n.usable[:, t]
        y = np.where(usable, n.y[:, t], 0.0)
        base = v2.base(params, phi)

        points = predictions(history, n.weekend[:, t], base)
        for name, p in (("model_v2", params), ("model_v2_weekly_wander", wander)):
            m, sd = v2.predict(states[name], phi, p)
            z = {lv: normal_quantile(0.5 + lv / 2) for lv in LEVELS}
            native = {lv: (m - z[lv] * sd, m + z[lv] * sd) for lv in LEVELS}
            score(name, m, native, t, usable, y)
            points[name] = m
        m, ranges = nightly.predict(filt, phi, day, params, config, LEVELS)
        score("nightly", m, ranges, t, usable, y)

        for name, m in points.items():
            r = own.setdefault(name, Ranges(count, spread))
            label = name if not name.startswith("model_v2") else name + "_own_range"
            score(label, m, r.ranges(m, LEVELS), t, usable, y)
            r.add(m, y, usable)

        for name, p in (("model_v2", params), ("model_v2_weekly_wander", wander)):
            v2.update(states[name], phi, y, usable, p, week=day // 7)
        nightly.update(filt, phi, y, day, usable, params, config)
        history.add(y, n.weekend[:, t], usable)
    return out


def _measures(s: Scores, mask: np.ndarray) -> dict:
    e = s.error[mask]
    if e.size == 0:
        return {"nights": 0}
    a = np.abs(e)
    out = {
        "nights": int(e.size),
        "mae": float(a.mean()),
        "median_ae": float(np.median(a)),
        "within_30": float((a <= 30).mean()),
        "bias": float(e.mean()),
    }
    for lv in LEVELS:
        key = f"{int(lv * 100)}"
        out[f"inside_{key}"] = float(s.inside[lv][mask].mean())
        out[f"width_{key}"] = float(np.median(s.width[lv][mask]))
    return out


def summarize(n: Nights, scores: dict[str, Scores], reference: str = "median_14", settled: int = 28) -> dict:
    """Scores over all scored nights, by how many nights came before, weekend or not, each tag, and
    per person against `reference` once `settled` nights are in."""
    seen = np.cumsum(n.usable, axis=1) - n.usable  # earlier recorded nights
    subsets = {"all": n.usable, "weekend": n.usable & n.weekend, "weeknight": n.usable & ~n.weekend}
    for lo, hi in BUCKETS:
        subsets[f"after_{lo}_to_{hi - 1}" if hi < 10_000 else f"after_{lo}_or_more"] = n.usable & (seen >= lo) & (seen < hi)
    for name, tag in n.tags.items():
        subsets[name] = n.usable & tag
    out: dict = {name: {m: _measures(s, mask) for m, s in scores.items()} for name, mask in subsets.items()}
    late = n.usable & (seen >= settled)
    ref = np.abs(scores[reference].error)
    paired = {}
    for m, s in scores.items():
        if m.endswith("_own_range"):
            continue
        diff = np.where(late, np.abs(s.error) - ref, np.nan)
        have = (~np.isnan(diff)).sum(axis=1) > 0
        per = np.nanmean(diff[have], axis=1)
        paired[m] = {
            "mean_diff": float(per.mean()),
            "se": float(per.std(ddof=1) / np.sqrt(len(per))) if len(per) > 1 else None,
            "share_better": float((per < 0).mean()),
            "people": int(len(per)),
        }
    out["paired_vs_" + reference] = paired
    return out
