#!/usr/bin/env python3
"""Reads the files in Screens/Features, for check-walls.py (their format is in Screens/Package.swift)."""
from pathlib import Path

PACKAGES = Path(__file__).resolve().parents[1] / "Packages"


def parts(root=PACKAGES):
    """{name: [[word, …], …]} for each feature's file."""
    folder = root / "Screens" / "Features"
    files = sorted(folder.iterdir()) if folder.is_dir() else []
    return {f.name: [line.split() for line in f.read_text().splitlines() if line.split()]
            for f in files if not f.name.startswith(".")}


def faults(root=PACKAGES):
    screens = root / "Screens"
    if not (screens / "Features").is_dir():
        return []
    listed = parts(root)
    return [f"{folder.name} has no file in Screens/Features, so the app doesn't have it"
            for folder in sorted((screens / "Sources").glob("*Pages"))
            if folder.name != "AllPages" and folder.name[:-5] not in listed]
