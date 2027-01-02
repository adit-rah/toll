# Windows

`WindowEngine` turns a window, a moment and a size into shapes. `WindowDrawing` puts them on screen.

## Adding a window
Add `Sources/WindowEngine/Resources/<id>.json`. No engine code, unless it needs a kind of thing no
window has had. `roofs.json`, `sea.json` and `plain.json` are typed by hand. The other six are
written by `Tools/make-windows.py`, which works out their shapes: change those there.

- `id`, `version`, `engine` (the oldest that can draw it, now 4).
- `evening` and `morning`: where the light sets and rises: a share of the width, and how high above
  the horizon the land stands there. A test compares it with the shapes.
- `line`: how far that evening line is above the home screen's first word. `reach`: how high above
  the line the land may go there. `soft`: how many points more the land takes to turn into the page's
  ground, by night and by day.
- `landIsGround`: the near land is the page's ground as it is. Without it, it's darkened until the
  quietest words read on the lightest thing there.
- `contrast`: for a pale sky, how well words have to read on it. `cloudy`: no stars or moon. `rim`:
  the edge of a globe, for each time.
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
| `street` | Houses down both sides of a street: how far off each begins and ends, how high, gable or not |
| `stars` | Faint stars while it's still evening |
| `globe` | A world seen from high up: the horizon curves and the sky goes on round it |
| `smoke`, `drift`, `fall` | What moves: smoke, things crossing or land going by, rain or snow |

Any layer can have:

| key | what it does |
|---|---|
| `when` | All of `tall`, `big`, `page`, `small`, `snow`, `unlocked`, `lit`, `night` |
| `paint`, `day`, `opacity`, `lockedOpacity` | Its colors |
| `by` | How strong it is at each of the five times |
| `hides` | The light goes down behind it |
| `beyond` | It's farther off than the light |
| `mono` | It's in the one-color picture, this strong |
| `mirror` | Also upside down below the horizon |
| `fits` | How high it stands. It's drawn lower where a view may not go that high |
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
rest when the lock comes, and nothing moves after it. Smoke thins to nothing before the lock.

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

## Where a view stands
One number places it: `Placement.land`, where the page's first word on the land begins. The skyline,
the edge of the ground and the light follow from it (`Stage`), and nothing follows from the hour, so
the land never moves. Slots of sky under 4 points between shapes are filled in; leave 5 or more where
a gap is meant, or mark the layer `open`.

## The light
`LightRule` says where it is, from the minutes to the lock or since the unlock, and nothing else does.
Someone sees it move only twice: `Arrival`, as apps lock by hand and on the first look after the
unlock.

## Checking it
`WINDOWS_SVG_OUT=<folder> swift test --filter writePictures` writes pictures on any machine.
Add the window to `Nights.windows` in the tests, and the light, words and movement tests cover it.

## Words
`Picture.ink` is for the words given in `Placement.words`. Nothing small is drawn behind them.
`Picture.ground` is the color under a page's own words, dark enough for the quietest.

## What crosses the sky
Clouds and birds cross steadily, in at one side and out at the other (`Crossing`). Where they are comes
from the clock and the launch's `seed` alone, so they're in the same place behind the next page.

The eye is under one layer of cloud. So how high something hangs over the land is how near it is, and
that one number gives its speed, size, paleness, haze and how far it gives way to a tilt.

- `clouds`: `wind` (points a second for the nearest; less than zero blows left), `lanes` of `[height
  over the land, width, how heaped]` from far to near, `by` at each of the five times, `heavy` for gray
  weather, and `rest`, where they stand when nothing moves. Two or three lanes. Smoke, rain and snow lean
  the way the wind goes. Lanes that pass words are faint, and thinned until every word reads on them,
  wherever the cloud is.
- `passing`: a `crow`, `gulls`, `geese` or the light of a `plane`, `up` so many points over the land,
  and `by`. Birds are for the day and the early evening. Minutes pass between two. They fly under the
  words, and with nothing moving there are none. They have no faces.

A cloud is drawn once and then only moved. Only a bird is drawn for each frame, in a canvas as small as
it is, and nothing is worked out until the next one comes.

`WINDOWS_FILM=<folder> WINDOWS_FILM_OF=roofs,13,0,12,2 swift test --filter writeFrames` writes frames on
Linux: window, hour, minute, how many, seconds apart. A sixth number starts that long after the next
bird comes.
