# Windows

`WindowEngine` turns a window, a moment and a size into shapes. `WindowDrawing` puts them on screen.

## Adding a window
Add `Sources/WindowEngine/Resources/<id>.json`. No engine code. `roofs.json`, `sea.json` and
`plain.json` are the examples.

- `id`, `version`, `engine` (1), `lightX` (where the light hangs, as a share of the width).
- `edge`: how high above the horizon the window's land stands. The engine also looks at the shapes.
- `scrim`: how much the evening sky behind words is darkened. `cloudy`: no stars or moon.
- `sky` (four colors, top to horizon) and `land` (far, middle, near) for `eve`, `late`, `lock`,
  `day` and `dawn`.
- `layers`, back to front. `hides: true` marks land the light goes down behind. `mono` puts a layer
  in the one-color picture. `when` is any of `tall`, `snow`, `unlocked`, `night`.

| kind | what it draws |
|---|---|
| `shape` | A path. Points are `fx dx dy`: share of the width, points across, points below the horizon (negative is above); `b` is the bottom |
| `roofline`, `ridge` | Roofs or hills made from a seed |
| `windows` | Lit windows on a roofline. They go out as the lock nears |
| `ripples`, `shimmer`, `glow` | Water, the light on water, a glow |
| `smoke`, `drift`, `fall` | What moves: smoke, something crossing (`layers` inside it), rain or snow |

A window has one moving layer at most. A widget has no moving layer: the thing is drawn still. Layers after it are drawn in front of it.

`drift` slides its shapes without bending them, so a rower whose oars pull needs a new kind here.

Colors are `#rrggbb`, a name (`far`, `mid`, `near`, `sky0` to `sky3`, `lit`, `air`, `snow`,
`white`, `black`) or `mix(a,b,share)`. A gradient is a list of `"offset color"`.

A window that lives outside the package draws with `WindowSpec.read(data)`.

## A bad file
`WindowSpec.faults(in: data)` says what's wrong in words, and the tests fail with it. A file with
any fault is refused whole, and the phone draws Plain sky. A misspelled key is a fault. A filled
shape ends with `Z`, so a path cut off part way shows. If you add a key or a kind, add its check in
`SpecCheck.swift` in the same change.

## The land
The land is drawn smaller when words leave the light no way down, so give shapes sizes that still
read at a fifth. Slots of sky under 4 points between shapes are filled in; leave 5 or more where a
gap is meant.

## Checking it
`WINDOWS_SVG_OUT=<folder> swift test --filter writePictures` writes pictures on any machine.
Add the window to `Nights.windows` in the tests, and the light, words and movement tests cover it.

## Words
`Picture.ink` is for the words given in `Placement.words`, and the picture carries their shade.
For words anywhere else, `WindowEngine.words(_:_:_:)` says which ink and how much scrim.
