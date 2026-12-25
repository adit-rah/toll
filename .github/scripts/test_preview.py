"""python3 .github/scripts/test_preview.py: when the second app's build may be sent."""

import datetime
import importlib.util
import pathlib

spec = importlib.util.spec_from_file_location("preview", pathlib.Path(__file__).with_name("preview.py"))
preview = importlib.util.module_from_spec(spec)
spec.loader.exec_module(preview)


def tags(*patterns, prefix=True, everything=False):
    return {"source": {"isAllMatch": everything, "patterns": [{"pattern": p, "isPrefix": prefix} for p in patterns]}}


def archive(audience="INTERNAL_ONLY"):
    return {"actionType": "ARCHIVE", "buildDistributionAudience": audience}


def workflow(**changes):
    return {"name": "w", "isEnabled": True, "tagStartCondition": tags("next-"), "actions": [archive()], **changes}


today = workflow(tagStartCondition=tags("v"), actions=[archive("APP_STORE_ELIGIBLE")])
assert preview.unsafe([workflow()], [today]) == []
assert preview.unsafe([], [today])
assert preview.unsafe([workflow(isEnabled=False)], [today])
assert preview.unsafe([workflow(actions=[archive("APP_STORE_ELIGIBLE")])], [today])
assert preview.unsafe([workflow(actions=[archive(None)])], [today])
assert preview.unsafe([workflow(actions=[])], [today])
assert preview.unsafe([workflow(branchStartCondition={"source": {}})], [today])
assert preview.unsafe([workflow(scheduledStartCondition={"source": {}})], [today])
assert preview.unsafe([workflow(), workflow(tagStartCondition=None, actions=[archive(None)])], [today])
assert preview.unsafe([workflow()], [workflow(tagStartCondition=tags(everything=True))])
assert preview.unsafe([workflow()], [workflow(tagStartCondition=tags("n"))])
assert preview.unsafe([workflow()], [workflow(tagStartCondition=tags("next-1", prefix=False))])
assert preview.unsafe([workflow()], [workflow(tagStartCondition=tags("n", prefix=False))]) == []
assert preview.unsafe([workflow()], [workflow(isEnabled=False, tagStartCondition=tags(everything=True))]) == []
print("ok: only internal builds, from next- tags, that nothing else builds")

now = datetime.datetime(2026, 12, 25, 12, tzinfo=datetime.timezone.utc)
ran = [{"startedDate": "2026-12-25T10:00:00Z", "finishedDate": "2026-12-25T10:30:00Z"},
       {"startedDate": "2026-12-25T11:45:00+00:00"}, {}]
assert preview.hours(ran, now) == 0.75
print("ok: compute hours")
