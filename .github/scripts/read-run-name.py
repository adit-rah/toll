#!/usr/bin/env python3
"""Reads what a render run was asked for out of its name (`run-name` in render.yml).

    read-run-name.py '<name>'    prints it as JSON, or fails if the name doesn't say all of it

A name GitHub cut off has lost its `end`, and any other name never had one: leave such a run to GitHub.
A push answers {"push": true}: the run's head commit message says which variants.
"""
import json
import sys


def read(name):
    if not (name.startswith("render {") and name.endswith("} end")):
        return None
    try:
        return json.loads(name[len("render "):-len(" end")])
    except json.JSONDecodeError:
        return None


if __name__ == "__main__":
    asked = read(sys.argv[1])
    if asked is None:
        sys.exit("this name doesn't say all of what was asked")
    print(json.dumps(asked))
