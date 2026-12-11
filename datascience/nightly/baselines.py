"""The plain predictions a nightly prediction has to beat, and an honest range for any of them.

Every baseline reads only the person's earlier recorded nights. Before the first one, each predicts
what the artifact's base predicts, as the model does, so all of them start from the same place.
"""

from __future__ import annotations

from dataclasses import dataclass

import numpy as np

from dusk_model.insights import normal_quantile

from .filter import quantiles

DEPTH = 28  # nights kept: the longest trailing window
KIND_DEPTH = 8  # nights of the same kind (weekend or not) for the kind median


@dataclass
class History:
    """The last nights each person recorded, newest last; NaN where there aren't that many yet."""

    all: np.ndarray  # (P, DEPTH)
    weekend: np.ndarray  # (P, KIND_DEPTH)
    weekday: np.ndarray  # (P, KIND_DEPTH)

    @classmethod
    def empty(cls, people: int) -> "History":
        return cls(
            np.full((people, DEPTH), np.nan),
            np.full((people, KIND_DEPTH), np.nan),
            np.full((people, KIND_DEPTH), np.nan),
        )

    def add(self, y: np.ndarray, weekend: np.ndarray, usable: np.ndarray) -> None:
        self.all = _push(self.all, y, usable)
        self.weekend = _push(self.weekend, y, usable & weekend)
        self.weekday = _push(self.weekday, y, usable & ~weekend)


def _push(buf: np.ndarray, y: np.ndarray, which: np.ndarray) -> np.ndarray:
    shifted = np.concatenate([buf[:, 1:], y[:, None]], axis=1)
    return np.where(which[:, None], shifted, buf)


def _nan(fn, values: np.ndarray, fallback: np.ndarray) -> np.ndarray:
    seen = ~np.isnan(values).all(axis=1)
    out = fallback.copy()
    if seen.any():
        out[seen] = fn(values[seen], axis=1)
    return out


def predictions(h: History, weekend: np.ndarray, base: np.ndarray) -> dict[str, np.ndarray]:
    """Tonight's prediction by each baseline. `base` is the artifact's base for tonight."""
    last = h.all[:, -1]
    median14 = _nan(np.nanmedian, h.all[:, -14:], base)
    kind = np.where(weekend[:, None], h.weekend, h.weekday)
    return {
        "last_night": np.where(np.isnan(last), base, last),
        "mean_7": _nan(np.nanmean, h.all[:, -7:], base),
        "median_7": _nan(np.nanmedian, h.all[:, -7:], base),
        "mean_14": _nan(np.nanmean, h.all[:, -14:], base),
        "median_14": median14,
        "median_28": _nan(np.nanmedian, h.all, base),
        # Weekends and weeknights apart: the last 8 of tonight's kind, else the last 14 of any.
        "median_kind": _nan(np.nanmedian, kind, median14),
    }


class Ranges:
    """A range for any point prediction from its own past errors: the equal-tailed quantiles of the
    last `window` errors (split-conformal ranks). Until `min_errors` are in, a normal range with the
    artifact's spread for a new person, √(noise_sd² + prior sd²)."""

    def __init__(self, people: int, spread: float, window: int = 56, min_errors: int = 10):
        self.errors = np.zeros((people, window))
        self.count = np.zeros(people, dtype=np.int64)
        self.spread = spread
        self.min_errors = min_errors

    def ranges(self, m: np.ndarray, levels=(0.5, 0.8, 0.9)) -> dict[float, tuple[np.ndarray, np.ndarray]]:
        own = np.minimum(self.count, self.errors.shape[1]) >= self.min_errors
        out = {}
        for level in levels:
            z = normal_quantile(0.5 + level / 2.0) * self.spread
            lo, hi = quantiles(self.errors, self.count, level)
            out[level] = (np.where(own, m + lo, m - z), np.where(own, m + hi, m + z))
        return out

    def add(self, m: np.ndarray, y: np.ndarray, usable: np.ndarray) -> None:
        rows = np.arange(len(y))
        slot = self.count % self.errors.shape[1]
        self.errors[rows, slot] = np.where(usable, y - m, self.errors[rows, slot])
        self.count = self.count + usable.astype(np.int64)
