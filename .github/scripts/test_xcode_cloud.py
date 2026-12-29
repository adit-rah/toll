"""python3 .github/scripts/test_xcode_cloud.py: who a release may reach."""

import importlib.util
import pathlib

spec = importlib.util.spec_from_file_location("xc", pathlib.Path(__file__).with_name("xcode-cloud.py"))
xc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(xc)


def group(internal=True, public_link=False, testers=1):
    return {"internal": internal, "public_link": public_link, "testers": testers}


assert xc.founders_only([group()]) == []
assert xc.founders_only([group(), group(), group(internal=False, testers=0)]) == []
assert xc.founders_only([])
assert xc.founders_only([group(testers=0)])
assert xc.founders_only([group(testers=3)])
assert xc.founders_only([group(testers=2), group(testers=1)])
assert xc.founders_only([group(), group(internal=False)])
assert xc.founders_only([group(), group(testers=0, public_link=True)])
print("ok: only founders")


def workflow(audience="INTERNAL_ONLY", pattern="v", **changes):
    return {"name": "w", "isEnabled": True,
            "tagStartCondition": {"source": {"isAllMatch": False, "patterns": [{"pattern": pattern, "isPrefix": True}]}},
            "actions": [{"actionType": "BUILD"}, {"actionType": "ARCHIVE", "buildDistributionAudience": audience}],
            **changes}


assert xc.store_eligible([workflow()]) == []
assert xc.store_eligible([workflow(), workflow("APP_STORE_ELIGIBLE", "store-v")]) == []
assert xc.store_eligible([workflow("APP_STORE_ELIGIBLE")])
assert xc.store_eligible([workflow(None)])
assert xc.store_eligible([workflow(), workflow("APP_STORE_ELIGIBLE", "s")])
assert xc.store_eligible([workflow(), workflow("APP_STORE_ELIGIBLE", "store-v", branchStartCondition={"a": 1})])
assert xc.store_eligible([workflow(), workflow("APP_STORE_ELIGIBLE", tagStartCondition={"source": {"isAllMatch": True}})])
assert xc.store_eligible([])
assert xc.store_eligible([workflow(isEnabled=False)])
assert xc.store_eligible([workflow("APP_STORE_ELIGIBLE", isEnabled=False), workflow()]) == []
print("ok: unfinished builds stay internal")


def run(number, ref, sha):
    return {"attributes": {"number": number, "sourceCommit": {"commitSha": sha}},
            "relationships": {"sourceBranchOrTag": {"data": {"id": ref}}}}


refs = [{"id": i, "type": "scmGitReferences", "attributes": {"name": n, "kind": k}}
        for i, n, k in [("1", "v1.0.0", "TAG"), ("2", "main", "BRANCH"), ("3", "claude/x", "BRANCH")]]
number_of = lambda *runs: (xc.newest_run(list(runs), refs, "v1.0.0", "aa") or {"attributes": {"number": None}})["attributes"]["number"]
assert number_of(run(1, "1", "aa"), run(2, "2", "bb")) == 1
assert number_of(run(1, "2", "aa")) == 1
assert number_of(run(1, "1", "aa"), run(2, "2", "aa")) == 2
assert number_of(run(1, "3", "aa"), run(2, "2", "bb")) is None
assert xc.named(refs, "main", "TAG") is None and xc.named(refs, "main", "BRANCH")["id"] == "2"
print("ok: a build from main counts for its tag, at its own commit only")
