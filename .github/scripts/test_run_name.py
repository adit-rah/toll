#!/usr/bin/env python3
"""Tests read-run-name.py on names GitHub really gave, and that render.yml still writes that form."""
import importlib.util
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("reader", HERE / "read-run-name.py")
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)

# As the API gave it back for the same expression: several lines, quotes, and what GitHub escapes.
WHOLE = r'''render {"scenarios":"new-list: tap --label \"A row\" --wait-timeout 5\nnew-unlock: tap --label \"It's urgent\"; wait 1.5\nnew-\u003cb\u003e\u0026é\\xy","variants":"light ax5","device":"iPhone SE (3rd generation)","full_size":true} end'''
# The same with a long list: GitHub cut it.
CUT = r'''render {"scenarios":"new-list: tap --label \"A row\" --wait-timeout 5\nnew-unlock: tap --label \"It's urgent\"; wait 1.5\nnew-\u003cb\u003e\u0026é\\xyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy...'''

assert reader.read(WHOLE) == {
    "scenarios": 'new-list: tap --label "A row" --wait-timeout 5\n'
                 'new-unlock: tap --label "It\'s urgent"; wait 1.5\nnew-<b>&\u00e9\\xy',
    "variants": "light ax5",
    "device": "iPhone SE (3rd generation)",
    "full_size": True,
}, reader.read(WHOLE)
print("ok: several lines and quoted steps are read back")
assert reader.read(CUT) is None and reader.read(CUT + " end") is None
for other in ("render", "A commit's message", 'render {"scenarios":"a', ""):
    assert reader.read(other) is None, other
assert reader.read('render {"push":true} end') == {"push": True}
print("ok: a cut or unknown name is left to GitHub")

workflow = (HERE.parent / "workflows" / "render.yml").read_text()
named = workflow.split("run-name:", 1)[1].split("\non:", 1)[0]
asked = workflow.split("workflow_dispatch:", 1)[1].split("\n  push:", 1)[0]
inputs = re.findall(r"^      (\w+):$", asked, re.M)
assert inputs == ["scenarios", "variants", "device", "full_size"], inputs
for key in inputs:
    assert f'"{key}":' in named and f"toJSON(inputs.{key})" in named, f"run-name doesn't carry {key}"
assert "}} end'" in named and '{"push":true} end' in named
print("ok: render.yml's name carries every input")
