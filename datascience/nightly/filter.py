"""Tonight's expected time to fall asleep: a small Kalman filter on the sleep model's four features.

The outcome is the sleep model's: minutes from planned bedtime to Health's sleep onset. The features are
the artifact's (intercept, start offset per 30 minutes, weekend, late home), and the prior is its base
and prior sd, so on the first night this predicts what the base does. What differs from the model's
own estimate (`dusk_model.model.predict`):
- **The usual time moves every night.** The intercept's variance grows by `level_sd`² for each
  calendar night since the last recorded one, so nights missed or away count as time passing. The
  other three numbers hold still. This is the model's `intercept_week_sd`, nightly, with no forgetting.
- **A wild night moves it less.** A night's surprise is clipped at `clip` predicted sds (scaled by
  the person's own noise) before it is learned: a robust Kalman step.
- **The range comes from the person's own surprises.** Each night's surprise, divided by its predicted
  sd, goes into a window of the last `window` nights. Once `min_errors` are in, the range is that
  window's equal-tailed quantiles times tonight's predicted sd, so skewed and heavy-tailed nights get
  an honest range. Before then it is the normal range with the person's noise scale κ².

Every array is per person, so many people run at once; each step is a few multiplies on a 4×4, written
out in a fixed order so a Swift copy would be short.
"""

from __future__ import annotations

from dataclasses import dataclass

import numpy as np

from dusk_model.artifact import Params
from dusk_model.insights import normal_quantile

N = 4


@dataclass(frozen=True)
class Config:
    level_sd: float = 8.0  # minutes the usual time can move in a night
    clip: float = 2.0  # surprises past this many sds are clipped before learning
    scale_forgetting: float = 0.95  # memory of the noise scale κ², per night learned
    scale_prior_nights: float = 5.0  # nights of κ² = 1 it starts from
    window: int = 56  # nights of surprises the range is read from
    min_errors: int = 10  # surprises needed before the range is read from them


@dataclass
class State:
    mean: np.ndarray  # (P, 4) the four numbers, base included
    cov: np.ndarray  # (P, 4, 4)
    day: np.ndarray  # (P,) the day of the last night learned, −1 before one
    scale_sum: np.ndarray  # (P,) forgetting sum of squared surprises (in sds, clipped at 3)
    scale_nights: np.ndarray  # (P,)
    errors: np.ndarray  # (P, window) surprises in sds, oldest overwritten first
    count: np.ndarray  # (P,) surprises written so far

    @classmethod
    def prior(cls, params: Params, config: Config, people: int) -> "State":
        cov = np.zeros((people, N, N))
        for i in range(N):
            cov[:, i, i] = params.prior_sd[i] * params.prior_sd[i]
        return cls(
            mean=np.repeat((params.theta + params.prior_mean)[None], people, axis=0),
            cov=cov,
            day=np.full(people, -1, dtype=np.int64),
            scale_sum=np.zeros(people),
            scale_nights=np.zeros(people),
            errors=np.zeros((people, config.window)),
            count=np.zeros(people, dtype=np.int64),
        )


def scale2(state: State, config: Config) -> np.ndarray:
    a0 = config.scale_prior_nights
    return (a0 + state.scale_sum) / (a0 + state.scale_nights)


def _moved(state: State, day: np.ndarray, config: Config) -> np.ndarray:
    """The covariance tonight: the intercept's variance grown by the nights since the last one learned."""
    passed = np.where(state.day >= 0, np.maximum(day - state.day, 0), 0).astype(float)
    cov = state.cov.copy()
    cov[:, 0, 0] = cov[:, 0, 0] + config.level_sd * config.level_sd * passed
    return cov


def _gauge(state: State, phi: np.ndarray, day: np.ndarray, params: Params, config: Config):
    """Tonight's mean, the covariance times φ, and the predicted variance S before the noise scale."""
    cov = _moved(state, day, config)
    v = np.zeros_like(phi)
    for i in range(N):
        for j in range(N):
            v[:, i] = v[:, i] + cov[:, i, j] * phi[:, j]
    m = np.zeros(len(phi))
    s = np.full(len(phi), params.noise_sd * params.noise_sd)
    for i in range(N):
        m = m + phi[:, i] * state.mean[:, i]
        s = s + phi[:, i] * v[:, i]
    return m, cov, v, s


def quantiles(errors: np.ndarray, count: np.ndarray, level: float) -> tuple[np.ndarray, np.ndarray]:
    """Equal-tailed order statistics of each row's filled errors, at ranks ⌊(n+1)·a⌋ and ⌈(n+1)·(1−a)⌉
    with a = (1 − level)/2, kept inside 1…n: the split-conformal ranks, so n errors give a range that
    holds at least `level` of new nights if the person's nights are exchangeable."""
    n = np.minimum(count, errors.shape[1])
    filled = np.where(np.arange(errors.shape[1])[None, :] < n[:, None], errors, np.inf)
    ordered = np.sort(filled, axis=1)
    a = (1.0 - level) / 2.0
    lo_rank = np.clip(np.floor((n + 1) * a).astype(np.int64), 1, np.maximum(n, 1))
    hi_rank = np.clip(np.ceil((n + 1) * (1.0 - a)).astype(np.int64), 1, np.maximum(n, 1))
    rows = np.arange(len(n))
    return ordered[rows, lo_rank - 1], ordered[rows, hi_rank - 1]


def predict(
    state: State, phi: np.ndarray, day: np.ndarray, params: Params, config: Config, levels=(0.5, 0.8, 0.9)
) -> tuple[np.ndarray, dict[float, tuple[np.ndarray, np.ndarray]]]:
    """Tonight's expected onset and its ranges, {level: (low, high)}, in minutes from planned bedtime."""
    m, _, _, s = _gauge(state, phi, day, params, config)
    sd = np.sqrt(s)
    wide = np.sqrt(s * scale2(state, config))
    own = np.minimum(state.count, config.window) >= config.min_errors
    ranges = {}
    for level in levels:
        z = normal_quantile(0.5 + level / 2.0)
        lo, hi = quantiles(state.errors, state.count, level)
        ranges[level] = (
            np.where(own, m + lo * sd, m - z * wide),
            np.where(own, m + hi * sd, m + z * wide),
        )
    return m, ranges


def update(state: State, phi: np.ndarray, y: np.ndarray, day: np.ndarray, usable: np.ndarray,
           params: Params, config: Config) -> None:
    """Learns one night for everyone; rows where `usable` is false don't change."""
    m, cov, v, s = _gauge(state, phi, day, params, config)
    e = y - m
    z = e / np.sqrt(s)
    k2 = scale2(state, config)
    limit = config.clip * np.sqrt(s * k2)
    learned = np.clip(e, -limit, limit)
    mean = state.mean.copy()
    for i in range(N):
        mean[:, i] = mean[:, i] + v[:, i] / s * learned
    for i in range(N):
        for j in range(N):
            cov[:, i, j] = cov[:, i, j] - v[:, i] * v[:, j] / s
    lam = config.scale_forgetting
    scale_sum = lam * state.scale_sum + np.minimum(z * z, 9.0)
    scale_nights = lam * state.scale_nights + 1.0
    slot = state.count % config.window
    errors = state.errors.copy()
    rows = np.arange(len(y))
    errors[rows, slot] = np.where(usable, z, errors[rows, slot])

    state.mean = np.where(usable[:, None], mean, state.mean)
    state.cov = np.where(usable[:, None, None], cov, state.cov)
    state.day = np.where(usable, day, state.day)
    state.scale_sum = np.where(usable, scale_sum, state.scale_sum)
    state.scale_nights = np.where(usable, scale_nights, state.scale_nights)
    state.errors = errors
    state.count = state.count + usable.astype(np.int64)
