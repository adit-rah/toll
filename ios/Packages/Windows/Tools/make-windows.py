"""Writes the window files whose shapes are too many to type: run `python3 Tools/make-windows.py`
from the package folder, then `swift test`. Change a window here, never in its file.

Coordinates are those of a 390 by 844 window with the horizon at 270. A point is three numbers: a
share of the width, points right of that, points below the horizon."""

import json
import math
import random
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "Sources" / "WindowEngine" / "Resources"
TIMES = ["eve", "late", "lock", "day", "dawn"]


def n(v):
    return f"{round(v, 4):g}" if abs(v) < 2 else f"{round(v, 1):g}"


def pt(share, dx=0, dy=0):
    y = dy if isinstance(dy, str) else n(dy)
    return f"{n(share)} {n(dx)} {y}"


def poly(*points):
    return "M " + " L ".join(pt(*p) for p in points) + " Z"


def rect(a, b, y0, c, d, y1):
    """From (share a, b points, y0) to (share c, d points, y1)."""
    return poly((a, b, y0), (c, d, y0), (c, d, y1), (a, b, y1))


def shape(d, paint, **more):
    return {"kind": "shape", "d": d, "paint": [paint] if isinstance(paint, str) else paint, **more}


def line(d, width, paint, **more):
    return shape(d, paint, stroke=round(width, 2), **more)


def window(name, sky, land, layers, evening, morning, line, **more):
    table = lambda rows: {t: rows[i].split() for i, t in enumerate(TIMES)}
    spec = {"id": name, "version": 1, "engine": 4, "evening": evening, "morning": morning,
            "line": line, **more,
            "sky": table(sky), "land": table(land)}
    head = ",\n".join(f"  {json.dumps(k)}: {json.dumps(v)}" for k, v in spec.items())
    body = ",\n".join("    " + json.dumps(layer) for layer in layers)
    (OUT / f"{name}.json").write_text(f'{{\n{head},\n  "layers": [\n{body}\n  ]\n}}\n')


def midpoints(amplitude, seed, rough, steps, x0, x1, y):
    r = random.Random(seed)
    p = [r.uniform(-1, 1) * amplitude, r.uniform(-1, 1) * amplitude]
    a = amplitude
    for _ in range(steps):
        q = []
        for i in range(len(p) - 1):
            q += [p[i], (p[i] + p[i + 1]) / 2 + r.uniform(-1, 1) * a]
        p = q + [p[-1]]
        a *= rough
    return [(x0 + (x1 - x0) * i / (len(p) - 1), y + v) for i, v in enumerate(p)]


def clouds(seed, wind, lanes, by=(0.9, 0.8, 0.4, 1, 0.9), rest=30, **more):
    """Lanes from far to near: points over the land, how wide, how heaped up."""
    return {"seed": seed, "wind": wind, "rest": rest, "by": list(by), "lanes": lanes, **more}


def passing(kind, up, by=(0.9, 0, 0, 1, 1)):
    return {"kind": kind, "up": up, "by": list(by)}


# Mountain lake

def lake():
    far_peaks = [(0, -64), (0.13, -92), (0.2, -86), (0.27, -104), (0.33, -140), (0.42, -188)]
    far_peaks += midpoints(20, 11, 0.5, 3, 0.56, 0.86, -120) + [(1, -84)]
    near_peaks = [(0, -96), (0.16, -58), (0.34, -16), (0.5, -5), (0.66, -14), (0.86, -52), (1, -70)]
    through = lambda p: " ".join(pt(x, 0, y) for x, y in p)
    mountain = lambda p, amp, seed, paint, mono: {
        "kind": "ridge", "through": through(p), "amplitude": amp, "seed": seed, "paint": paint,
        "fits": 200, "hides": True, "mirror": 0.72, "mono": mono}
    dark = "mix(near,black,0.15)"
    lite = "mix(sky3,near,0.35)"

    u = 1.05 * 46 / 4.2  # one meter, for a boat 46 points below the far shore
    at = lambda x, y: (0, x * u, 46 + y * u)
    q = lambda *p: " ".join(pt(*at(*v)) for v in p)
    hull = lambda f: (
        f"M {q(f(-2.1, -0.42))} Q {q(f(0, -0.26), f(2.15, -0.52))} Q {q(f(1.75, 0.12), f(1.2, 0.14))}"
        f" L {q(f(-1.5, 0.14))} Q {q(f(-2.0, 0.10), f(-2.1, -0.42))} Z")
    same = lambda x, y: (x, y)
    water = lambda x, y: (x, -0.7 * (y - 0.12))
    stroke = {"about": pt(*at(0.08, -0.30)), "every": 4.8,
              "keys": [[0, 0, 0, -20], [0.38, 0, 0, 17], [1, 0, 0, -20]]}
    oar = {"about": pt(*at(-0.42, -0.40)), "every": 4.8, "keys": [
        [0, 0, 0, -40], [0.38, 0, 0, 34], [0.48, 0, -0.5 * u, 28], [0.88, 0, -0.5 * u, -36],
        [1, 0, 0, -40]]}
    man = lambda x, y: (x + 0.08, y - 0.30)
    body = (f"M {q(man(-0.17, 0))} L {q(man(-0.13, -0.62))} Q {q(man(0, -0.74), man(0.15, -0.62))}"
            f" L {q(man(0.18, 0))} Z")
    boat = [
        shape(hull(water), dark, opacity=0.3),
        shape(rect(0, -0.1 * u, 46 + 0.93 * u, 0, 0.24 * u, 46 + 0.3 * u), dark, opacity=0.3,
              when=["unlocked"]),
    ]
    for i in range(3):
        x, y = -(2.0 + i * 1.5), 0.12 + 0.10 * i
        boat.append(line(f"M {q((x, y))} L {q((x - 1.1 - 0.5 * i, y))}", max(0.4, 0.06 * u), lite,
                         opacity=round(0.45 - 0.13 * i, 2), when=["unlocked"]))
    boat += [
        shape(hull(same), dark, mono=0.8),
        line(f"M {q((-2.1, -0.42))} Q {q((0, -0.26), (2.15, -0.52))}", max(0.5, 0.07 * u), lite),
        shape(body, dark, when=["unlocked"], swing=stroke, mono=0.8),
        {"kind": "dots", "d": pt(*at(*man(-0.01, -0.88))) + " " + n(0.165 * u), "paint": [dark],
         "when": ["unlocked"], "swing": stroke, "mono": 0.8},
        line(f"M {q(man(-0.02, -0.52))} L {q(man(-0.52, -0.30))}", 0.12 * u, dark,
             when=["unlocked"], swing=stroke),
        line(f"M {q((-0.42, -0.70))} L {q((-0.42, 0.38))}", max(0.5, 0.07 * u), lite,
             when=["unlocked"], swing=oar),
        line(f"M {q((-0.42, 0.22))} L {q((-0.42, 0.52))}", 0.15 * u, lite,
             when=["unlocked"], swing=oar),
    ]

    x = 0.86
    # Locked, the far shore is darker than the canvas's "far": it stands against the sky.
    window(
        "lake",
        ["#22315c #56587f #a9707c #e2a07e", "#0d1637 #1a2650 #34386a #5f527f",
         "#060b1f #0a132e #121d40 #1f2a52", "#88b2d4 #7fadcf #b6d0e0 #dde8ec",
         "#7396b8 #b0c2cf #ecccb8 #f8dcb6"],
        ["#6f6284 #403f64 #1a1d38", "#232a56 #161d3d #090e20", "#0d112e #0e1631 #060a18",
         "#a2b6c8 #64809f #334a68", "#a8b0c1 #71809b #3d4c66"],
        [
            shape("M 0 0 0 H 1 0 V b H 0 0 Z",
                  ["0 mix(sky3,near,0.12)", "0.32 mix(sky2,near,0.16)", "0.62 mix(sky1,near,0.22)",
                   "1 mix(sky0,near,0.35)"], hides=True, mono=0.2),
            mountain(far_peaks, 4.2, 6, ["0 mix(far,sky3,0.10)", "1 mix(far,sky3,0.5)"], 0.36),
            mountain(near_peaks, 6, 20, ["0 mid", "1 mix(mid,far,0.55)"], 0.5),
            # Locked, the near ones grow paler toward the water.
            {"kind": "ridge", "through": through(near_peaks), "amplitude": 6, "seed": 20,
             "paint": ["0 #0e1631", "1 #131c3f"], "fits": 200, "mirror": 0.72, "by": [0, 0, 1, 0, 0]},
            {"kind": "ripples", "seed": 5, "count": 34, "paint": ["mix(sky3,far,0.4)"],
             "opacity": 0.16},
            shape(rect(0, 0, -1, 1, 0, 1.2), "near", opacity=0.55),
            shape(poly((x, -6, -1), (x, -6, -8), (x, 0, -12.5), (x, 6, -8), (x, 6, -1)), "near",
                  mono=0.8),
            shape(rect(x, -1.6, -7.6, x, 1.6, -3.8), "lit", day=["mix(near,far,0.5)"],
                  lockedOpacity=0.85, mono=1),
            {"kind": "shimmer", "seed": 7, "at": pt(x), "base": 3, "below": 36, "size": 3,
             "spread": 1, "paint": ["lit"], "opacity": 0.36, "afterDark": True},
            shape(rect(0.815, 0, 1, 0.86, 0, 2.3), dark, when=["big"], mono=0.5),
            shape(rect(0.815, 0, 1, 0.815, 1, 7.4), dark, when=["big"], open=True),
            shape(rect(0.84, 0, 1, 0.84, 1, 7.4), dark, when=["big"], open=True),
            {"kind": "drift", "when": ["big"], "speed": 3, "rest": 0.795, "margin": 30,
             "about": pt(0, 0, 46), "arrive": [-37.5, 0.21],
             "swing": {"about": pt(0, 0, 46), "every": 4.8,
                       "keys": [[0, 0, 0, 0], [0.38, round(0.2 * u, 1), 0, 0], [1, 0, 0, 0]]},
             "layers": boat},
            {"kind": "ridge", "base": 190, "amplitude": 26, "seed": 34, "paint": ["near"]},
        ],
        [0.77, 101.8], [0.3, 99.3], 201, reach=122, soft=[0, 70],
        clouds=clouds(11, 6, [[150, 170, 0.15], [206, 130, 0.7], [256, 220, 1]]),
        passing=[passing("geese", 212)])


# Rain: a street, in meters, seen from 4.2 meters up. The engine builds its houses.

def rain():
    eye = 4.2
    across = lambda x, z: (0.5, 400 * x / z)
    down = lambda y, z: -6 - 400 * (y - eye) / z
    haze = "mix(far,sky3,0.3)"
    end = lambda share, when: shape(rect(share, -47, -47, share, 47, -3), haze, hides=True,
                                    when=[when])
    layers = [
        {"kind": "roofline", "base": -3, "low": 20, "high": 56, "widths": [14, 30], "scale": 0.7,
         "pitched": 0.2, "seed": 6, "paint": [haze], "hides": True, "mono": 0.45},
        end(0.5, "page"), end(0.6, "small"),
        shape("M 0 0 12.7 H 1 0 V b H 0 0 Z", ["0 mix(far,sky3,0.35)", "0.5 mid", "1 mix(mid,near,0.33)"],
              hides=True, mono=0.2),
        {"kind": "street", "seed": 5,
         "left": [[5, 12.5, 13, 0], [12.5, 20, 10.4, 1], [20, 29, 13.4, 0], [29, 40, 10.6, 1],
                  [40, 56, 12.6, 0]],
         "right": [[5, 14, 10.6, 0], [14, 23, 13.2, 0], [23, 33, 10.8, 1], [33, 45, 12.8, 0],
                   [45, 58, 10.4, 1]]},
    ]

    z = 17.5
    post, head = across(-3.9, z)[1], across(-2.6, z)[1]
    top, foot = down(6.6, z), down(0, z)
    post_rect = lambda a, y0, b, y1: rect(0.5, a, y0, 0.5, b, y1)
    layers += [
        shape(post_rect(post - 1.1, top, post + 1.1, foot), "near", mono=0.8, open=True),
        shape(post_rect(post, top, head, top + 1.6), "near", open=True),
        shape(post_rect(post - 2, foot - 9, post + 2, foot), "near", open=True),
        {"kind": "glow", "at": pt(0.5, head, top + 3), "radius": [88, 88],
         "paint": ["0 lit 0.55", "0.25 lit 0.16", "1 lit 0"], "opacity": 1, "lockedOpacity": 0.55, "afterDark": True},
        shape(post_rect(head - 7, top + 1, head + 4, top + 4.2), "#ffe6bd", day=["near"],
              lockedOpacity=0.55, mono=1),
        {"kind": "shimmer", "seed": 3, "at": pt(0.5, head), "base": foot + 3, "below": 500,
         "size": 30, "paint": ["lit"], "opacity": 0.34, "afterDark": True, "glint": True},
        {"kind": "shimmer", "seed": 6, "base": 78, "below": 534, "size": 25.2, "spread": 1.5, "opacity": 0.26,
         "when": ["lit"], "glint": True},
        {"kind": "fall", "seed": 3, "count": 190, "size": 40, "speed": 248, "slant": 0.13,
         "paint": ["#dfe8f2"]},
    ]
    window(
        "rain",
        ["#26344b #3f5068 #5f6b7c #8a8a8c", "#111b2d #1a283e #29394f #3f4d60",
         "#080e19 #0c1522 #121d2c #1a2736", "#98a9b4 #a0aeb7 #bcc5ca #d2d6d6",
         "#8a9baa #a9b6bf #c4cbcd #d9dad4"],
        ["#56657a #334153 #1a2331", "#27354a #162131 #0b121c", "#121b29 #0b121d #060a11",
         "#97a6b1 #687885 #3e4c5a", "#9dabb5 #6e7d8a #445260"],
        layers, [0.5, 46], [0.5, 46], 173, reach=38, contrast=5.9, cloudy=True,
        clouds=clouds(13, -6, [[110, 300, 0.2], [165, 250, 0.45], [222, 320, 0.5]],
                      (0.8, 0.7, 0.5, 0.9, 0.9), heavy=0.55))


# Night train

def train():
    going = lambda speed, every, layers: {
        "kind": "drift", "speed": speed, "every": every, "layers": layers}
    village = []
    for share, down, more in [
        (0.42, 3, {"lockedOpacity": 0.9}), (0.45, 5, {"goesOut": 0.15}),
        (0.52, 2, {"goesOut": 0.21}), (0.18, 6, {"goesOut": 0.3}), (1.3, 4, {"lockedOpacity": 0.9}),
        (1.36, 5, {"goesOut": 0.15}), (1.72, 3, {"goesOut": 0.21})]:
        village.append(shape(rect(share, 0, down, share, 2.2, down + 2.2), "lit", opacity=0.9,
                             afterDark=True, **more))
    hill = lambda base, amp, seed, rough, paint, mono, **more: {
        "kind": "ridge", "base": base, "amplitude": amp, "seed": seed, "roughness": rough,
        "loops": True, "paint": paint, "hides": True, "mono": mono, **more}
    def wires(tall, sag, when):
        x, gap = 0.3, 0.62
        out = [shape(rect(x, -1.3, tall - 8, x, 1.3, 24), "near", mono=0.8, open=True)]
        for q in range(3):
            y = tall + q * 9
            out.append(shape(rect(x, -2.6, y, x, 2.6, y + 1.8), "near", open=True))
            out.append(line(f"M {pt(x, 0, y)} Q {pt(x + gap / 2, 0, y + sag)} {pt(x + gap, 0, y)}",
                            0.8, "near", mono=0.5))
        return {**going(-15, gap, out), "when": [when]}

    window(
        "train",
        ["#24305a #5a5080 #b26a74 #eba070", "#0e1534 #1c214c #3c3364 #7a4f6d",
         "#060a1c #0b1029 #141738 #241f45", "#8ab2d2 #84aecd #b9d1de #e0e8e8",
         "#7b99b6 #b3c1cb #ecceb6 #f7dcb2"],
        ["#7a5672 #443655 #1d1a30", "#38315f #1f1d3c #0c0c1f", "#191838 #101127 #070816",
         "#a6b2c0 #6f7c94 #3d4860", "#b0aab4 #7a7a8f #474a62"],
        [
            going(-1.6, 2, [hill(-20, 16, 12, 0.45, ["0 mix(far,sky3,0.15)", "1 mix(far,sky3,0.4)"],
                                 0.3, depth=50)] + village),
            going(-4, 2, [hill(14, 7, 15, 0.42, ["0 mid", "1 mix(mid,near,0.8)"], 0.45)]),
            wires(-30, 18.2, "page"),
            wires(-78, 26, "small"),
        ], [0.79, 17.5], [0.46, 12.5], 163,
        # Farther off than the farthest hills, so the train leaves them behind more slowly.
        clouds=clouds(17, -2.3, [[62, 190, 0.1], [112, 130, 0.6], [168, 200, 0.9]]),
        passing=[passing("crow", 130)])


# First snow

def snow():
    r = random.Random(9)
    firs = []
    for x in range(-6, 900, 7):  # far enough for a wide widget, drawn small
        tall = r.uniform(12, 30)
        firs.append(poly((0, x, -4), (0, x + 3.6, -4 - tall), (0, x + 7.2, -4)))
    share, ground, z = 0.27, 46, 0.8
    at = lambda x, y: (share, x * z, ground + y * z)
    box = lambda x, y, w, h: rect(share, x * z, ground + y * z, share, (x + w) * z,
                                  ground + (y + h) * z)
    prints = []
    for q in range(15):
        v = q / 15
        wob = (1.6 if q % 2 else -1.6) * (1 + 2 * v)
        prints.append(f"{pt(share + 0.42 * v ** 1.4, 12 * z + 2 + wob, ground + 8 + 534 * 0.62 * v ** 1.5)}"
                      f" {n(1 + 2.6 * v)}")
    flakes = lambda seed, count, speed, **more: {
        "kind": "fall", "seed": seed, "count": count, "speed": speed, "slant": 0.05,
        "paint": ["white"], **more}
    window(
        "snow",
        ["#2b3f63 #5d6c8c #9f8f9f #dcb3a0", "#142039 #20314f #3a4a69 #5f6a85",
         "#0a1222 #101b30 #1a2842 #283a57", "#8fb2cc #9dbacf #c4d5de #e2e8ea",
         "#88a3bb #b9c8d3 #e4d8d0 #f4e4d2"],
        ["#8a8fa8 #5b6a8a #26324c", "#40506e #2c3a56 #121b2d", "#22304a #18233a #0a111f",
         "#c6d1da #a2b5c6 #4d627a", "#c3ccd6 #9fb0c1 #4e6077"],
        [
            {"kind": "ridge", "base": -62, "amplitude": 22, "seed": 8, "roughness": 0.5,
             "depth": 102, "paint": ["0 mix(far,sky2,0.25)", "1 mix(far,sky3,0.55)"],
             "hides": True, "mono": 0.2},
            shape(" ".join(firs), "mix(mid,far,0.25)", open=True, mono=0.3),
            shape(f"M {pt(0, 0, -6)} Q {pt(0.4, 0, -19)} {pt(1, 0, -5)} V b H 0 0 Z",
                  ["0 mix(far,white,0.14)", "1 mid"], mono=0.45, hides=True),
            shape(poly(at(-26, 3), at(-26, -17), at(-4, -34), at(30, -17), at(30, 3)), "near",
                  mono=0.8),
            shape(poly(at(-32, -15), at(-4, -37), at(36, -15), at(-4, -31)), "mix(far,white,0.5)",
                  lockedOpacity=0.85, mono=1),
            {"kind": "glow", "at": pt(*at(-8, -6)), "radius": [46, 22], "paint": ["lit"],
             "opacity": 0.5, "lockedOpacity": 0.22, "afterDark": True},
            shape(box(-15, -12, 10, 9), "#ffd9a0", lockedOpacity=0.75, afterDark=True, mono=1),
            shape(box(-10.6, -12, 1.1, 9), "near"),
            shape(box(8, -13, 8, 16), "mix(near,far,0.35)"),
            {"kind": "dots", "d": " ".join(prints), "squash": 0.6, "paint": ["mid"],
             "opacity": 0.42, "by": [1, 0.4, 0, 1, 1]},
            flakes(6, 130, 11),
            flakes(7, 80, 20, sway=6),
        ],
        [0.74, 63.5], [0.27, 68], 209, soft=[42, 42], cloudy=True,
        clouds=clouds(19, -5, [[92, 260, 0.15], [140, 210, 0.45], [196, 280, 0.6]],
                      (0.7, 0.7, 0.4, 0.9, 0.9), heavy=0.3),
        passing=[passing("crow", 138)])


# Night flight

def wing():
    layers = [
        {"kind": "stars", "seed": 14, "count": 17, "deep": 0.6},
        shape("M 0 0 0 H 1 0 V b H 0 0 Z", ["0 mix(far,sky3,0.6)", "0.18 far", "1 near"],
              hides=True, mono=0.3),
    ]
    for q in range(9):  # the cloud deck: long low swells, faster the nearer
        v = q / 9
        color = f"mix(mix(far,sky3,{n(0.42 * (1 - v))}),near,{n(0.9 * v)})"
        swell = {"kind": "ridge", "deep": round(v ** 1.5, 4), "base": 4,
                 "amplitude": round(2 + 13 * v, 1), "seed": 63 + q, "roughness": 0.42,
                 "depth": round(26 + 70 * v, 1), "loops": True, "paint": [color], "opacity": 0.62}
        if q == 4:  # one bank catches the light
            swell["paint"] = [f"mix({color},sky3,0.16)"]
            swell["day"] = [f"mix({color},white,0.16)"]
        layers.append({"kind": "drift", "speed": round(0.8 + 5 * v, 2), "every": 2,
                       "layers": [swell]})

    skin = "mix(near,black,0.25)"

    def plane(tip, when):
        """The wing, with its tip this share of the way across."""
        leading = (f"M {pt(0, -6, 214)} L {pt(tip, -14, 38)} Q {pt(tip, -2, 34)}"
                   f" {pt(tip, 5, 11)}")

        def on_wing(t, c):
            le = (tip * t, -6 - 2 * t, 214 - 176 * t)
            if t < 0.55:
                u = t / 0.55
                te = (0.2 + 0.26 * u, 0, 276 - 118 * u)
            else:
                u = (t - 0.55) / 0.45
                te = (0.46 + (tip - 0.46) * u, -4 * u, 158 - 113 * u)
            return pt(*[a + (b - a) * c for a, b in zip(le, te)])

        panel = lambda *points: line("M " + " L ".join(on_wing(*p) for p in points), 0.9,
                                     f"mix({skin},sky3,0.2)", when=[when])
        return [
            shape(f"{leading} L {pt(tip, 9, 11)} Q {pt(tip, 7, 36)} {pt(tip, -4, 45)}"
                  f" L {pt(0.46, 0, 158)} L {pt(0.2, 0, 276)} L {pt(0, -6, 374)} Z", skin,
                  mono=0.6, when=[when]),
            line(leading, 1.3, f"mix({skin},sky3,0.6)", when=[when]),
            panel((0.06, 0.72), (0.30, 0.72), (0.55, 0.70), (0.86, 0.66)),
            *[panel((t, 0.72 if t < 0.5 else 0.69), (t, 0.99)) for t in (0.30, 0.55, 0.72)],
            {"kind": "dots", "d": pt(tip, 9, 11) + " 1.7", "paint": ["#8fe6bd"],
             "day": ["#5d8f7c"], "opacity": 0.95, "lockedOpacity": 0.5, "mono": 1,
             "when": [when]},
        ]

    layers += [
        {"kind": "glow", "base": 16, "radius": [120, 26], "opacity": 0.34, "when": ["lit"]},
        *plane(0.66, "page"), *plane(0.8, "small"),
    ]
    window(
        "wing",
        ["#101f47 #33457a #96668a #f0a171", "#070e28 #101b42 #2a2d61 #8a5470",
         "#03071a #070d26 #0d1535 #1c2148", "#7aaad8 #74a6d2 #b4d0e2 #e4ecee",
         "#4f7fb5 #8fb3d2 #e8d2be #fbe0ae"],
        ["#8a6a8e #4e4a78 #1b2148", "#3a3a70 #232a57 #0c1230", "#171f45 #101734 #060a1c",
         "#e2e8ec #bccddb #456482", "#d9dde2 #b3c3d3 #46607d"],
        layers, [0.8, 0], [0.27, 0], 199, soft=[0, 70],
        clouds=clouds(23, 2.2, [[52, 260, 0.05], [128, 320, 0.1]], (0.7, 0.7, 0.4, 0.7, 0.8)),
        passing=[passing("plane", 84, (0.5, 0.9, 0, 0, 0))])


# Orbit

def orbit():
    W, hz, H = 390, 349, 845
    R, air = W * 2.1, 36
    rim = [f"{n((R + air * q) / (R + air))} rim {a}" for q, a in
           ((0, 0.92), (0.06, 0.62), (0.14, 0.4), (0.26, 0.24), (0.42, 0.13),
            (0.62, 0.06), (0.82, 0.02), (1, 0))]

    def rough(points, seed, a, steps):
        r = random.Random(seed)
        for _ in range(steps):
            q = []
            for (x0, y0), (x1, y1) in zip(points, points[1:]):
                q += [(x0, y0), ((x0 + x1) / 2 + r.uniform(-0.12, 0.12) * (x1 - x0),
                                 (y0 + y1) / 2 + r.uniform(-1, 1) * a)]
            points = q + [points[-1]]
            a *= 0.55
        return points

    deep = H - hz
    place = lambda rows: [(W * a, hz + deep * b) for a, b in rows]
    roads = [rough(place([(-0.05, 0.30), (0.22, 0.24), (0.44, 0.36), (0.58, 0.62), (0.52, 0.98)]),
                   12, 16, 5),
             rough(place([(1.02, 0.24), (0.88, 0.34), (0.84, 0.56), (1.02, 0.78)]), 16, 12, 4)]
    along = [p for road in roads for p in road]
    hubs = [along[int(len(along) * v)] for v in
            (0.03, 0.12, 0.2, 0.27, 0.34, 0.42, 0.5, 0.62, 0.72, 0.8, 0.88, 0.96)]
    hubs += place([(0.2, 0.5), (0.33, 0.72), (0.1, 0.8)])
    r = random.Random(8)
    lamps = [[], [], []]
    towns_by = [1, 0.75, 0.32, 0.12, 0.12]

    def dot(x, y, size, strength):
        if y > hz + 16 + (x - W / 2) ** 2 / (2 * R):
            band = 0 if strength > 0.75 else 1 if strength > 0.55 else 2
            lamps[band].append(f"0 {n(x)} {n(y - hz)} {n(size)}")

    for x, y in along:
        if r.random() < 0.8:
            dot(x + r.gauss(0, 2.2), y + r.gauss(0, 1.6), r.uniform(0.3, 0.7), r.uniform(0.3, 0.8))
    glows = []
    for x, y in hubs:
        size = r.uniform(0.5, 1.5)
        glows.append({"kind": "glow", "at": pt(x / W, 0, y - hz),
                      "radius": [round(13 * size, 1), round(6 * size, 1)], "paint": ["lit"],
                      "opacity": 0.34, "by": towns_by})
        for _ in range(int(26 * size)):
            dot(x + r.gauss(0, 4.6 * size), y + r.gauss(0, 1.9 * size), r.uniform(0.35, 0.95),
                r.uniform(0.5, 1))
    towns = [{"kind": "dots", "d": " ".join(band), "paint": ["lit"], "opacity": strength,
              "by": towns_by}
             for band, strength in zip(lamps, (0.92, 0.68, 0.46)) if band]

    def weather(down, speed, wide, thick, seed):
        r = random.Random(seed)
        lenses = []
        for q in range(7):
            long = wide * r.uniform(0.35, 1)
            x, y = W * 2 * (q + r.uniform(0.1, 0.9)) / 7, down + r.uniform(-1, 1) * thick * 1.6
            full, t = long * r.uniform(0.35, 0.65), thick * r.uniform(0.5, 1)
            at = lambda a, b: pt(0, x + a, y + b)
            lenses.append(
                f"M {at(0, 0)} C {at(full * 0.45, 0)} {at(full * 0.6, -t)} {at(full, -t)}"
                f" C {at(full + (long - full) * 0.4, -t)} {at(full + (long - full) * 0.6, 0)}"
                f" {at(long, 0)} C {at(long * 0.7, t * 0.5)} {at(long * 0.3, t * 0.5)} {at(0, 0)} Z")
        return {"kind": "drift", "when": ["unlocked", "big"], "speed": speed, "every": 2,
                "layers": [shape(" ".join(lenses), "mix(white,rim,0.45)", opacity=0.34,
                                 by=[0.45, 0.3, 0, 1, 0.9])]}

    window(
        "orbit",
        ["#02040d #030614 #050a1e #0a1430", "#02030b #030511 #04081a #081028",
         "#010207 #02030b #030511 #050918", "#03050f #050a1b #08122e #0f2350",
         "#03050f #050a1b #08122e #0f2350"],
        ["#0c1e3e #07132a #040b1a", "#081731 #050e20 #030814", "#050f22 #030a17 #02060f",
         "#16406c #0c274b #081731", "#123058 #0a1f3e #071429"],
        [
            {"kind": "stars", "seed": 14, "count": 40, "deep": 0.95},
            {"kind": "globe", "radius": [2.1, air], "paint": rim, "beyond": True},
            {"kind": "globe", "radius": [2.1],
             "paint": ["0 near", "0.93 mid", "0.985 far", "1 mix(far,rim,0.5)"], "hides": True,
             "mono": 0.36},
            # Its edge catches the light.
            {"kind": "glow", "base": 9.5, "radius": [105, 12],
             "paint": ["0 #dbe8ff 0.55", "0.4 rim 0.18", "1 rim 0"], "opacity": 1, "when": ["lit"]},
            *glows,
            *towns,
            {"kind": "drift", "when": ["unlocked", "big"], "speed": 4.5, "rest": 0.5, "margin": 200,
             "layers": [{"kind": "dots", "d": pt(0, 0, -46) + " 1.6", "paint": ["white"]}]},
            # Weather far below. What's nearer the edge is farther off: thinner and slower.
            *[weather(*band) for band in ((34, 1.1, 130, 2.6, 4), (58, 1.8, 170, 4.6, 5),
                                          (92, 2.8, 230, 8, 6))],
        ], [0.77, 0], [0.27, 0], 187,
        rim=dict(zip(TIMES, ["#7fb4ff", "#4f86e0", "#24477f", "#a9d4ff", "#a9d4ff"])))


for make in (lake, rain, train, snow, wing, orbit):
    make()
