"""python3 .github/scripts/test_xcode_cloud.py: who a release may reach."""

import importlib.util
import pathlib

spec = importlib.util.spec_from_file_location("xc", pathlib.Path(__file__).with_name("xcode-cloud.py"))
xc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(xc)


def group(name="Founders", internal=True, public_link=False, testers=2):
    return {"name": name, "internal": internal, "public_link": public_link, "testers": testers}


assert xc.founders_only([group()]) == []
assert xc.founders_only([group(), group("Empty", testers=0)]) == []
assert xc.founders_only([])
assert xc.founders_only([group(testers=0)])
assert xc.founders_only([group("Friends")])
assert xc.founders_only([group(), group("Friends", testers=1)])
assert xc.founders_only([group(), group("Friends", internal=False, testers=1)])
assert xc.founders_only([group(), group("Open", testers=0, public_link=True)])
assert xc.founders_only([group(internal=False)])
assert not any("Friends" in p for p in xc.founders_only([group("Friends")])), "logs are public: no names"
print("ok: only founders")
