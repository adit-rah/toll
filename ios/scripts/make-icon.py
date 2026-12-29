#!/usr/bin/env python3
"""The app icon: one lit window in a dark roof, under the rooftops window's evening sky.

    make-icon.py          writes the three 1024 pictures of the asset catalog (needs Chromium)
    make-icon.py --check  says whether the catalog still matches the numbers and colors here

Change a number or a color below, run it, and commit the pictures.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

IOS = Path(__file__).resolve().parent.parent
CATALOG = IOS / "App/Assets.xcassets/AppIcon.appiconset"
ENGINE = IOS / "Packages/Windows/Sources/WindowEngine"

# The drawing, on a 1024 square. No corners of its own: iOS cuts them.
SIZE = 1024
SKY_HEIGHT = 800
SKY_STOPS = (0, 0.4, 0.75, 1)
ROOF = ((0, 737), (614, 338), (1024, 604))  # left eave, ridge, right eave
WINDOW = {"x": 532, "y": 553, "width": 164, "height": 317, "rx": 26}
GLOW = {"cx": 614, "cy": 696, "rx": 328, "ry": 307}
GLOW_STOPS = ((0, 0.55), (0.5, 0.14), (1, 0))


def found(file, pattern):
    match = re.search(pattern, (ENGINE / file).read_text())
    if not match:
        sys.exit(f"make-icon: a color moved in {file}")
    return match[1]


def looks():
    """Each picture's sky, roof and light. The colored two are the rooftops window's own."""
    roofs = json.loads((ENGINE / "Resources/roofs.json").read_text())
    lamp = found("Palette.swift", r'static let lamp = Tint\("(#\w{6})"\)')
    # The brightest tone a lit window in the rooftops takes.
    bright = found("Layers.swift", r'Palette\.lamp\.mixed\(Tint\("(#\w{6})"\)')
    return {
        "AppIcon.png": (roofs["sky"]["eve"], roofs["land"]["late"][2], bright),
        "AppIcon-Dark.png": (roofs["sky"]["late"], roofs["land"]["lock"][2], lamp),
        # iOS colors this one itself, so it's gray.
        "AppIcon-Tinted.png": (["#1b1b1b", "#2a2a2a", "#3c3c3c", "#565656"], "#0b0b0b", "#ffffff"),
    }


def svg(sky, roof, light):
    stops = "".join(f'<stop offset="{at}" stop-color="{c}"/>' for at, c in zip(SKY_STOPS, sky))
    glow = "".join(
        f'<stop offset="{at}" stop-color="{light}" stop-opacity="{a}"/>' for at, a in GLOW_STOPS
    )
    left, ridge, right = (f"{x} {y}" for x, y in ROOF)
    oval = " ".join(f'{k}="{v}"' for k, v in GLOW.items())
    pane = " ".join(f'{k}="{v}"' for k, v in WINDOW.items())
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}">'
        f'<defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1">{stops}</linearGradient>'
        f'<radialGradient id="g">{glow}</radialGradient></defs>'
        f'<rect width="{SIZE}" height="{SKY_HEIGHT}" fill="url(#s)"/>'
        f'<path d="M{left}L{ridge}L{right}V{SIZE}H0z" fill="{roof}"/>'
        f'<ellipse {oval} fill="url(#g)"/><rect {pane} fill="{light}"/></svg>'
    )


def chromium():
    for name in (os.environ.get("CHROMIUM"), "/opt/pw-browsers/chromium", "chromium"):
        if name and shutil.which(name):
            return name
    sys.exit("make-icon: no Chromium. Set CHROMIUM to one.")


def write():
    with tempfile.TemporaryDirectory() as folder:
        for name, look in looks().items():
            page, shot = Path(folder, "icon.svg"), Path(folder, name)
            page.write_text(svg(*look))
            subprocess.run(
                [chromium(), "--headless", "--no-sandbox", "--hide-scrollbars",
                 "--force-color-profile=srgb", "--force-device-scale-factor=1",
                 f"--window-size={SIZE},{SIZE}", f"--screenshot={shot}", page.as_uri()],
                check=True, capture_output=True,
            )
            # No alpha: Apple refuses it in the icon.
            Image.open(shot).convert("RGB").save(CATALOG / name, optimize=True)


def check():
    wrong = []
    for name, (sky, roof, light) in looks().items():
        picture = Image.open(CATALOG / name)
        if picture.size != (SIZE, SIZE) or picture.mode != "RGB":
            wrong.append(f"{name}: {picture.size} {picture.mode}")
            continue
        middle = (WINDOW["x"] + WINDOW["width"] // 2, WINDOW["y"] + WINDOW["height"] // 2)
        for what, at, color in (("sky", (2, 1), sky[0]), ("roof", (2, 1021), roof),
                                ("window", middle, light)):
            want = tuple(bytes.fromhex(color[1:]))
            got = picture.getpixel(at)
            if max(abs(a - b) for a, b in zip(got, want)) > 3:
                wrong.append(f"{name}: the {what} is {got}, not {want}")
    print("\n".join(wrong) or "make-icon: the catalog matches")
    sys.exit(1 if wrong else 0)


if __name__ == "__main__":
    check() if "--check" in sys.argv[1:] else write()
