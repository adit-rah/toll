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
