import json
from datetime import date, datetime, time, timedelta, timezone

import numpy as np
import pytest

from dusk_model import artifact
from dusk_model.artifact import Params
from nightly import bedtime
from nightly import filter as nightly
from nightly.baselines import History, Ranges, predictions
from nightly.evaluate import Nights, run, summarize
from nightly.replay import calendar, totals
from nightly.study import ARTIFACT
from nightly.worlds import nights_for
from replay.health import records as health_records
from replay.health import write_export

CONFIG = nightly.Config()


@pytest.fixture(scope="module")
def params() -> Params:
    return Params.from_artifact(artifact.load(ARTIFACT))


def weeknight(people: int = 1) -> np.ndarray:
    return np.tile(np.array([1.0, 0.0, 0.0, 0.0]), (people, 1))


def learn(state, params, values, start=0, config=CONFIG):
    for k, y in enumerate(values):
        day = np.array([start + k])
        nightly.update(state, weeknight(), np.array([float(y)]), day, np.array([True]), params, config)


def tonight(state, params, day, config=CONFIG):
    m, ranges = nightly.predict(state, weeknight(), np.array([day]), params, config)
    return float(m[0]), {lv: (float(lo[0]), float(hi[0])) for lv, (lo, hi) in ranges.items()}


def test_the_first_night_is_the_base(params):
    state = nightly.State.prior(params, CONFIG, 1)
    phi = np.array([[1.0, 0.0, 1.0, 1.0]])
    m, _ = nightly.predict(state, phi, np.array([0]), params, CONFIG)
    assert m[0] == pytest.approx(params.theta[0] + params.theta[2] + params.theta[3])
    points = predictions(History.empty(1), np.array([True]), np.array([42.0]))
    assert all(v[0] == 42.0 for v in points.values())


def test_a_steady_person_is_learned_and_a_lasting_move_followed_within_a_week(params):
    state = nightly.State.prior(params, CONFIG, 1)
    learn(state, params, [60.0] * 28)
    assert tonight(state, params, 28)[0] == pytest.approx(60.0, abs=3.0)
    learn(state, params, [120.0] * 7, start=28)
    assert tonight(state, params, 35)[0] > 105.0


def test_a_wild_night_moves_the_prediction_less_than_a_plain_update(params):
    clipped = nightly.State.prior(params, CONFIG, 1)
    plain = nightly.State.prior(params, CONFIG, 1)
    loose = nightly.Config(clip=1e9)
    learn(clipped, params, [30.0] * 20)
    learn(plain, params, [30.0] * 20, config=loose)
    learn(clipped, params, [230.0], start=20)
    learn(plain, params, [230.0], start=20, config=loose)
    moved = tonight(clipped, params, 21)[0] - 30.0
    assert 0 < moved < 0.5 * (tonight(plain, params, 21, loose)[0] - 30.0)


def test_nights_without_data_leave_the_numbers_but_widen_tonight(params):
    state = nightly.State.prior(params, CONFIG, 1)
    learn(state, params, [45.0] * 14)
    before = (state.mean.copy(), state.count.copy())
    nightly.update(state, weeknight(), np.array([0.0]), np.array([14]), np.array([False]), params, CONFIG)
    assert np.array_equal(state.mean, before[0]) and np.array_equal(state.count, before[1])
    _, s_next = nightly._gauge(state, weeknight(), np.array([14]), params, CONFIG)[2:]
    _, s_later = nightly._gauge(state, weeknight(), np.array([28]), params, CONFIG)[2:]
    assert s_later[0] > s_next[0]


def test_the_range_reads_the_persons_own_surprises_once_there_are_enough():
    errors = np.array([[-3.0, -1.0, 0.0, 2.0, 5.0, 0.0, 0.0, 0.0]])
    lo, hi = nightly.quantiles(errors, np.array([5]), 0.5)
    # Five errors at 50%: ranks ⌊6·0.25⌋ = 1 and ⌈6·0.75⌉ = 5.
    assert (lo[0], hi[0]) == (-3.0, 5.0)
    lo, hi = nightly.quantiles(np.arange(100.0)[None, :], np.array([100]), 0.8)
    # Ranks 10 and 91 of 0…99.
    assert (lo[0], hi[0]) == (9.0, 90.0)


def test_ranges_hold_about_their_share_on_the_simulators_nights(params):
    n = nights_for("null", 300, seed=5, nights=56)
    scores = run(n, params, CONFIG, methods=("nightly", "median_14", "last_night"))
    out = summarize(n, scores)
    for m in ("nightly", "median_14"):
        assert 0.74 <= out["after_14_to_27"][m]["inside_80"] <= 0.88
    assert out["all"]["nightly"]["nights"] == int(n.usable.sum())
    assert out["all"]["nightly"]["mae"] < out["all"]["last_night"]["mae"]


def test_baselines_read_only_earlier_nights_and_weekends_apart():
    h = History.empty(1)
    for y, weekend in [(10.0, False), (20.0, False), (90.0, True), (30.0, False)]:
        h.add(np.array([y]), np.array([weekend]), np.array([True]))
    h.add(np.array([999.0]), np.array([False]), np.array([False]))
    got = predictions(h, np.array([True]), np.array([0.0]))
    assert got["last_night"][0] == 30.0
    assert got["median_14"][0] == 25.0
    assert got["median_kind"][0] == 90.0


def test_a_baselines_range_starts_wide_then_follows_its_errors():
    r = Ranges(1, spread=36.0, min_errors=3)
    lo, hi = r.ranges(np.array([0.0]))[0.8]
    assert hi[0] - lo[0] == pytest.approx(2 * 1.2815515655446004 * 36.0, rel=1e-6)
    for e in (-10.0, 0.0, 10.0):
        r.add(np.array([0.0]), np.array([e]), np.array([True]))
    lo, hi = r.ranges(np.array([5.0]))[0.8]
    assert (lo[0], hi[0]) == (-5.0, 15.0)


def test_a_replay_of_a_health_export_prints_totals_and_no_night(params, tmp_path):
    tz = timezone(timedelta(hours=-5))
    rng = np.random.default_rng(3)
    nights = []
    for k in range(60):
        if k % 9 == 4:
            continue
        day = date(2026, 1, 5) + timedelta(days=k)
        onset = datetime.combine(day, time(23, 0), tz) + timedelta(minutes=float(rng.normal(20, 25)))
        nights.append({"sleep_onset": onset.isoformat(), "asleep_min": 420})
    path = tmp_path / "export.xml"
    write_export(path, nights)
    records = health_records(path, time(23, 0), time(23, 30))
    n = calendar(records, params)
    assert n.shape == (1, 60) and int(n.usable.sum()) == len(records)
    report = totals(summarize(n, run(n, params, CONFIG)))
    text = json.dumps(report)
    assert "2026" not in text and "T23" not in text
    assert all("rows" not in methods for methods in report.values())
    assert report["all"]["nightly"]["nights"] == len(records)


def onsets(clocks, start=date(2026, 1, 5)):
    """Records with these onset times (h, m), one a night from a Monday."""
    out = []
    for k, (h, m) in enumerate(clocks):
        day = start + timedelta(days=k)
        onset = datetime.combine(day + timedelta(days=1 if h < 12 else 0), time(h, m))
        out.append({"night": day.isoformat(), "sleep_onset": onset.isoformat(), "weekend": day.weekday() in (4, 5)})
    return out


def test_the_fitted_bedtime_is_onboardings_circular_median_across_midnight():
    assert bedtime.circular_median([23 * 60 + 50, 10, 23 * 60 + 55]) == 23 * 60 + 55
    assert bedtime.circular_median([23 * 60 + 52, 8]) == 0
    weekday, weekend = bedtime.usual(onsets([(23, 50), (0, 10), (23, 55)] * 3))
    assert weekday == weekend


def test_weekends_are_set_apart_only_by_45_minutes_and_only_the_first_28_days_count():
    week = [(23, 0)] * 4 + [(0, 30), (0, 30)] + [(23, 0)]
    weekday, weekend = bedtime.usual(onsets(week * 4 + [(4, 0)] * 20))
    assert (weekday, weekend) == (time(23, 0), time(0, 30))
    near = [(23, 0)] * 4 + [(23, 30), (23, 30)] + [(23, 0)]
    weekday, weekend = bedtime.usual(onsets(near * 4))
    assert weekday == weekend == time(23, 0)
    with pytest.raises(ValueError):
        bedtime.usual(onsets([(23, 0)] * 5))
