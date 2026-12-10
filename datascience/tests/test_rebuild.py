"""The night log read as the app reads it, and the state rebuilt from it (#140)."""

from dusk_model.artifact import Params
from dusk_model.night import features, latest, revision
from dusk_model.person import PersonModel, rebuild
from export import rebuild as fixture
from export.v0 import artifact as v0

PARAMS = Params.from_artifact(v0())


def test_lines_without_a_revision_are_revision_one():
    assert revision({"night": "2026-11-10"}) == 1
    assert revision({"night": "2026-11-10", "rev": 3}) == 3


def test_the_highest_revision_wins_and_the_first_of_equals():
    lines = [
        {"night": "2026-11-11", "n": "a"},
        {"night": "2026-11-10", "rev": 1, "n": "b"},
        {"night": "2026-11-10", "rev": 2, "n": "c"},
        {"night": "2026-11-11", "rev": 1, "n": "d"},
        {"night": "2026-11-10", "rev": 2, "n": "e"},
    ]
    assert [r["n"] for r in latest(lines)] == ["c", "a"]


def test_nights_brought_back_after_a_reinstall_are_not_model_records():
    # D143: no planned hours, so Swift's reader can't decode them either; a correction keeps the mark.
    restored = {"night": "2026-11-09", "rev": 1, "dusk": {"restored": True, "ran": True}}
    corrected = {**restored, "rev": 2, "sleep_onset": "2026-11-09T23:10:00+00:00"}
    lines = [restored, corrected, {"night": "2026-11-10", "dusk": {"ran": True}}]
    assert [r["night"] for r in latest(lines)] == ["2026-11-10"]


def test_nights_brought_back_with_their_planned_hours_teach_what_the_originals_did():
    # D147: the ledger keeps bed, wake, the offset, away and home close to bed, so once Health's
    # sleep is read back a restored night reads as its original did.
    original = {
        "night": "2026-11-13", "rev": 2, "planned_bedtime": "2026-11-13T22:30:00+00:00",
        "bed": "2026-11-13T22:30:00+00:00", "planned_wake": "2026-11-14T07:00:00+00:00",
        "block_start": "2026-11-13T21:30:00+00:00", "action_offset_min": -30, "action_prob": 0.4,
        "model_version": "sleep-model.v2", "policy": "held", "hold_start": "2026-11-09",
        "home_arrival": "2026-11-13T22:10:00+00:00", "away_all_night": False, "weekend": True,
        "tz_changed": False, "sleep_onset": "2026-11-13T23:05:00+00:00", "dusk": {"ran": True},
    }
    restored = {
        **original, "action_prob": 1.0, "model_version": "restored", "policy": "restored",
        "dusk": {"ran": True, "restored": True},
    }
    del restored["hold_start"]
    assert latest([restored]) == [restored]
    assert features(restored, PARAMS) == features(original, PARAMS)
    assert rebuild(PARAMS, [restored]).state == rebuild(PARAMS, [original]).state


def test_the_fixture_holds_every_shape_and_every_case():
    lines = fixture.lines()
    assert any("bed" not in r for r in lines)
    assert any("bed" in r and "helper" not in r for r in lines)
    assert any("helper" in r and "record" not in r for r in lines)
    assert any(r.get("record") == 2 and r.get("rev") == 1 for r in lines)
    assert any(r.get("rev") == 3 for r in lines)
    assert any(r["dusk"].get("by") == "monitor" for r in lines)


def test_rebuilding_is_replaying_each_night_once_at_its_latest():
    lines = fixture.lines()
    person = PersonModel(PARAMS)
    used = 0
    for record in latest(lines):
        used += person.update(record)[0]
    assert rebuild(PARAMS, lines).state == person.state
    assert used >= 15
    # The correction wins: without it the twice-corrected night teaches something else.
    first_only = [r for r in lines if not (r["night"] == lines[3]["night"] and r.get("rev") == 3)]
    assert rebuild(PARAMS, first_only).state != person.state
