#!/usr/bin/env python3
"""Sets each tracked file under ios/ to a time that comes from what's in it.

A checkout stamps every file "now", so a saved build would be compiled again from nothing. With this an
unchanged file has the time it had when the build was saved, and a changed one hasn't.
"""
import os
import subprocess

listed = subprocess.run(["git", "ls-files", "-s", "-z", "--", "ios"], capture_output=True, check=True)
for entry in listed.stdout.split(b"\0"):
    if not entry:
        continue
    about, path = entry.split(b"\t", 1)
    mode, blob, _ = about.split()
    if mode.startswith(b"100"):
        stamp = 1_000_000_000 + int(blob[:7], 16)
        os.utime(path, (stamp, stamp))
