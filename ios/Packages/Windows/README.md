# Windows

`WindowEngine` turns a window, a moment and a size into shapes. `WindowDrawing` puts them on screen.

## Adding a window
Add `Sources/WindowEngine/Resources/<id>.json`. No engine code, unless it needs a kind of thing no
window has had. `roofs.json`, `sea.json` and `plain.json` are typed by hand. The other six are
written by `Tools/make-windows.py`, which works out their shapes: change those there.

- `id`, `version`, `engine` (the oldest that can draw it, now 2), `lightX` (where the light hangs, as a share of the width).
- `edge`: how high above the horizon the window's land stands. The engine also looks at the shapes.
- `scrim`: how much the evening sky behind words is darkened. `cloudy`: no stars or moon.
- `sky` (four colors, top to horizon) and `land` (far, middle, near) for `eve`, `late`, `lock`,
  `day` and `dawn`.
- `layers`, back to front.

| kind | what it draws |
|---|---|
| `shape` | A path, filled or stroked |
| `roofline`, `ridge` | Roofs or hills from a seed. A ridge can go `through` points someone drew, hang a share of the way down (`deep`), be a band (`depth`) or join itself (`loops`) |
| `windows` | Lit windows on a roofline. They go out as the lock nears |
| `dots` | Many small round things: `"share dx dy r ..."` |
| `ripples`, `shimmer`, `glow` | Water, the light on water, a glow |
| `stars` | Faint stars while it's still evening |
| `globe` | A world seen from high up: the horizon curves and the sky goes on round it |
| `smoke`, `drift`, `fall` | What moves: smoke, things crossing or land going by, rain or snow |

Any layer can have:

| key | what it does |
|---|---|
| `when` | All of `tall`, `big`, `snow`, `unlocked`, `night` |
| `paint`, `day`, `lockedPaint`, `opacity`, `lockedOpacity` | Its colors |
| `hides` | The light goes down behind it |
| `beyond` | It's farther off than the light |
| `mono` | It's in the one-color picture, this strong |
| `mirror` | Also upside down below the horizon |
| `fits` | It's pressed down to stay under words |
| `goesOut`, `afterDark` | A light that goes out as the lock nears; one that fades with daylight |
| `open` | Narrow gaps in it are meant |

A point is three words, `share dx dy`: share of the width, points across, points below the horizon
(negative is above). The third can be `b` (the bottom edge), `b-96` (up from it) or `t34` (down from
the top).

Colors are `#rrggbb`, a name (`far`, `mid`, `near`, `sky0` to `sky3`, `lit`, `air`, `snow`,
`white`, `black`) or `mix(a,b,share)`. A gradient is a list of `"offset color"` or
`"offset color strength"`.

A window that lives outside the package draws with `WindowSpec.read(data)`.

## Moving things
The moving layers sit together, and are one thing: the train's hills, wires and poles; the rain and
the light it shakes. A widget draws them still. Everything is timed back from the lock, so it's at
rest when the lock comes, and nothing moves after it.

- `drift` with `rest` crosses and comes in again. `arrive: [points lower, size]` brings it somewhere
  else to rest on its last crossing, as the boat comes to its jetty.
- `drift` with `every` repeats that share of the width apart and goes by without end.
- `swing` turns and shifts a drift, or one part of it, round and round: an oar, a stroke.
- `shimmer` with `glint` shakes.

## A bad file
`WindowSpec.faults(in: data)` says what's wrong in words, and the tests fail with it. A file with
any fault is refused whole, and the phone draws Plain sky. A misspelled key is a fault. A filled
shape ends with `Z`, so a path cut off part way shows. If you add a key or a kind, add its check in
`SpecCheck.swift` or `LayerCheck.swift` in the same change.

## The land
The land is drawn smaller when words leave the light no way down, so give shapes sizes that still
read at a fifth. Slots of sky under 4 points between shapes are filled in; leave 5 or more where a
gap is meant, or mark the layer `open`.

## Checking it
`WINDOWS_SVG_OUT=<folder> swift test --filter writePictures` writes pictures on any machine.
Add the window to `Nights.windows` in the tests, and the light, words and movement tests cover it.

## Words
`Picture.ink` is for the words given in `Placement.words`, and the picture carries their shade.
For words anywhere else, `WindowEngine.words(_:_:_:)` says which ink and how much scrim.

## A finger on the light
`pull` on `WindowView` (and `Placement`) draws the light down, 0 where it hangs and 1 out of sight.
`WindowEngine.pullDistance` says how many points that is, so it can stay under the finger.
