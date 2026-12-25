#!/usr/bin/env python3
"""Faults check-walls.py lets through. Exits 1 while it does."""
import importlib.util
import sys
import tempfile
from pathlib import Path

spec = importlib.util.spec_from_file_location("walls", Path(__file__).with_name("check-walls.py"))
walls = importlib.util.module_from_spec(spec)
spec.loader.exec_module(walls)

STRAY = [
    "let g = LinearGradient(colors: [.red, .blue], startPoint: .top, endPoint: .bottom)",
    "let v = view.overlay(.red)",
    "let v = view.foregroundStyle(on ? .red : .blue)",
    "let v = view.listRowBackground(.red)",
    "let v = view.colorMultiply(.red)",
    "let v = view.background(.ultraThinMaterial)",
    "let c = CGColor(red: 1, green: 0, blue: 0, alpha: 1)",
    "let v = view.fontWeight(.bold)",
    "let v = view.fontDesign(.serif)",
    'let f = UIFont(name: "Courier", size: 12)',
    "UIView.animate(withDuration: 1) { }",
    "let a = CABasicAnimation()",
    "let v = TimelineView(.animation) { _ in }",
    "let v = view.scrollTransition { c, _ in c }",
    "let v = view.navigationTransition(.zoom)",
]


def faults(files):
    with tempfile.TemporaryDirectory() as folder:
        for path, source in files.items():
            file = Path(folder) / path
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text(source + "\n")
        for package in Path(folder).iterdir():
            (package / "Package.swift").touch()
        return walls.faults(Path(folder))


missed = [s for s in STRAY if not faults({"Next/Sources/Next/A.swift": s})]

# After a rename, spelling the new name has to fail as spelling the old one did.
renamed = faults({
    "Look/Sources/Words/AppName.swift": 'let current = "Moonrise"',
    "Look/Sources/Words/B.swift": 'let s = "Pause Moonrise"',
})
if not any("spells" in f for f in renamed):
    missed.append('after a rename: "Pause Moonrise" typed into a sentence')

for m in missed:
    print("MISSED:", m)
print(f"{len(missed)} missed")
sys.exit(1 if missed else 0)
