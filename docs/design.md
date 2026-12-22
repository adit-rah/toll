# Design foundations

Carried over from Toll's design doc §2 (MVP spec §7: "Visual foundations and motion rules carry over"). Toll's components and screens are gone; what remains is the visual system, the motion rules with a table rewritten for this product's screens, and the accessibility bar. The accent is a placeholder until the product has a name and identity.

## 1. Principles

1. **One question per screen.** Status answers "is it blocked, and how many pauses are left." Nothing competes with that.
2. **A glance, then leave.** Under three seconds, under three taps. No screen is a destination.
3. **One accent.** Everything else is label grays and system backgrounds. Colour means something or it is not there.
4. **Numbers are the content.** Tabular numerals everywhere; weight and size make hierarchy; icons are rare.
5. **Negative space is the premium.** Fewer elements, larger margins. Fill nothing to fill it.
6. **System first.** Apple components, Dynamic Type, semantic colours, standard sheets and bars. No glass in content.
7. **Both appearances are first-class.** Every token has a light and dark value.
8. **Facts only, in the UI as in copy.** No celebratory motion, no confetti, no red alarms.
9. **The most important thing is the first thing seen** (decisions D105). Every screen has one or two things that matter most: on Tonight, the time and what it means. They hold the attention: biggest, highest, nearest the centre, steadiest. Anything else that pulls the eye first (an icon on its own above them, a heavier weight, a brighter colour, motion, a shift in position) is demoted or removed, however useful it is.

### 1.1 The attention check

Run it on every screen a change touches, before review, in the renders (light and wordless):
1. **Name the screen's one or two most important things.** If you can't, the screen has two jobs.
2. **Look at the render for a second, then away.** What did the eye land on first? It should be the thing you named.
3. **Find what drags the eye away,** and demote it: a glyph standing alone, an extra tier above the main thing, a weight or colour that outshouts it, anything that moves the main thing when the state changes.
4. **The worked rule for state glyphs** (D105): when a screen shows a time, the state's glyph stays small and inline, beside the words that say what the time means; when there is no time, the glyph stands alone and large in its place. The glyph never adds a tier above the time.

## 2. Foundations

### 2.1 Layout

The design canvas (**Sleep App Screens**, linked in `docs/design-brief.md`) is the measure: build each screen at the board's spacing, and where a gap is not in `TollSpacing`, add it there under the name the board uses it for (decisions D43).

- **Gutter** 24 pt (16 pt at 375 pt wide). Content starts under the 59 pt status area, in a 44 pt bar.
- **Titles:** setup 32/38, 28 pt under the bar; pushed screens 30/35, 8 pt under the bar, then 20 pt to the first card (`ScreenTitle`).
- **Cards:** `surface` with a `separator` hairline (`tollSurface`), 18 pt corners, 16 pt sides. Rows 60 pt with a 36 pt tile (editors, Ready, Settings), 58 pt (Blocks' rows), 56 pt and 52 pt with a 32 pt tile (apps lists); 14 pt from tile to text; detail 1 pt under the title. Note cards 14/16 padding; the stats card 18/16.
- **The main button's bottom edge sits on the bottom safe area** (34 pt on Face ID phones; 16 pt above the edge without a home indicator). A quiet link under it reaches 16 pt into the indicator's space (`tollBottomBar`, `SheetPage`). A bar that can gain or lose a quiet link keeps the link's room, empty where a state has none (`LinkRoom`), so its button stays on one line (D87, #135): the pause sheet, the purchase sheet and its outcomes, the home map.
- **Sheets:** iOS's shape and grabber; title 37 pt from the top; the board's height at the default text size, taller with larger text, full height at accessibility sizes.
- **Small phones and large text scroll;** the main button stays pinned.

### 2.2 Type

SF Pro at the boards' sizes, weights and line heights, with no extra letter spacing (the boards' Inter tracking does not carry over). Each size scales with Dynamic Type like the text style nearest it. Tokens are `TollType`, applied with `.tollType(_:)`, which also sets the line height the way CSS does.

| Token | Size / line | Weight | Use |
|---|---|---|---|
| `display` | 40/47 | semibold | Dusk's title, the first screen (Welcome until D165) |
| `setupTitle` · `screenTitle` | 32/38 · 30/35 | semibold | Setup titles · pushed screens' titles |
| `sheetTitle` | 24/28 | semibold | Sheet titles |
| `hero` · `heroSuffix` | 64/70 · 24 | semibold · medium | Home's big time and its am/pm; caps at AX2 |
| `stat` | 22/28 | semibold | This week's numbers |
| `lead` | 18/26 | regular | Dusk's line, the first screen |
| `button` · `bar` | 17 | semibold · regular | Buttons · the back button |
| `rowTitle` · `sheetBody` | 16/21 · 16/23 | medium · regular | Row titles · a sheet's sentence |
| `body` · `heroLine` · `link` · `quiet` | 15/21 · 15/20 | regular · regular · semibold · medium | Lines under titles · the hero's line · text links · quiet actions |
| `note` · `action` | 14/19 | regular · semibold | Note cards · "See all", "New" |
| `detail` · `trailing` | 13/18 | regular · semibold | A row's second line, footnotes · "On now" |
| `eyebrow` · `caption` | 12/16 | semibold uppercase, 0.8 apart · regular | Section headers · labels under stats |
| `micro` · `microNumber` · `microEyebrow` | 11/14 | medium · regular · semibold uppercase | Chart labels and values |

Times are the phone's 12- or 24-hour format with "am"/"pm" lowercase; Home's rows drop ":00" when both ends are whole hours ("9 am – 5 pm").

### 2.3 Colour

The canvas's tokens (sticky note s4), dark first (decisions D36). Light mode is worked out from the same names. Tokens live in `TollColor`. The warm tones are a choice of look.

- **No large bright area in either appearance.** Nothing in the app's own palette is pure white: light mode is warm paper, page and cards near 80% relative luminance, sheets and buttons included. Dark is a warm near-black.
- **Cards are no brighter than the page.** In light, `surface` sits a step darker than `bg` (1.07:1) and cards are edged with a one-pixel `separator` hairline (`tollSurface`), so tone and a line, not glare, set them apart. Setup's cards still draw `surface` alone, by tone only, until they move to `tollSurface`. Sheets and popovers are `surface` without a line; the system draws their edge. In dark, cards are a step lighter, with the same hairline. Tiles and tracks are one step further (`surfaceRaised`).
- **Text stays strong.** Body text (`label`) is 11:1 or more on every surface and tint; secondary text (`label2`), often small, 7.4:1 or more on the page, cards and tiles in light and 8.9:1 in dark, and 6.9:1 or more on a tint (D139, D166, D167). Increase Contrast takes text and the accent further (the second value in a cell). The measured ratios are in the contrast table below.
- **`label3` is for marks, never words** someone needs to read: chevrons, empty pips, outlines, dashed slots, a glyph beside a word. It is 3:1 or more on `bg` and `surface`. Disabled titles, footnotes and headers use `label2`. No word is drawn in it, Your sky's names included (D139).
- **Light is paper** (D167). The page is the page at every hour: Tonight, Dusk's first screen and Ready draw no sky in Light. Its ink is warm, in the paper's own hue (`label` `#1E1B17`, not a blue-grey). Filled amber areas (the main button, a chosen chip, a switch, the night's bar on the strip) take a honey, `#E2A854`, a step deeper than Dark's amber, with dark words `#1C1408` (8.6:1); its edge against the page is 1.8:1, so its words carry it, as on Night's panel, and a chosen chip adds a 1 pt `accent` edge (`accentFillEdge`) so the choice doesn't rest on hue. The amber ink `accent` `#744C0B` stays for words and for the filled marks that carry meaning (dots, pips, capacity bars, setup's progress, the home pin), 3:1 or more on the page.
- **Apple's chrome keeps Apple's colours:** the glass tab bar and back button, switches (tinted `accentFill`), alerts. The one exception is the segmented control's chosen segment, white by default, which takes `chosen`.
- **The block screen** (`TollScreenTime/ShieldIcon.swift`) is drawn by iOS from colours we pass, and iOS 26 keeps only some (D127). It is always Night, at any hour (D166), and nothing we fill on it is brighter than 3% of white. Ours: the title in Night's `label` `#E8CCA5` (10.3:1 on iOS's page), the subtitle in Night's `label2` `#CCB290` (7.8:1), the picture's tile in Night's amber panel `#3A2A16` and its moon and dots in Night's amber (6.4:1 and 6.8:1 on the tile). "Never mind" is Night's main button, the panel `#3A2A16`; iOS draws its label white whatever colour is passed (13.8:1 on it), and Night's `#EEBF7C` is passed in case iOS honours it (8.1:1). "Use a pause" is Night's `label` `#E8CCA5`, 6.7:1 on iOS's capsule. iOS's: the page (#222222, 1.6% of white, whatever we pass), the second button's grey capsule (about #40403F, 5.1%) and "Never mind"'s white label.
- **Night** (D166): from the night's lock starting to its end, the buffers included (the night's lock hours, the same ones `Selling` uses for the night), every token takes its Night value, whatever the appearance, through one trait set at the app's root (`NightTrait`, TollCore's `Palette` says when); iOS's chrome is dark then. True black, warm amber words, and nothing filled brighter than 3% of white: a night screen averages at most 2% of white. The Night table is below.
- **The launch screen is the dark page** (`LaunchBackground`), since the app opens dark by default, and the app asks iOS for the reading white point (`UIWhitePointAdaptivityStyleReading`), so True Tone adapts it as it does a reading app.

| Token | Dark | Light | Use |
|---|---|---|---|
| `bg` | `#131210` | `#EDEAE4` | Page |
| `surface` | `#1C1A17` | `#E6E3DC` | Cards, rows |
| `sheet` | `#1C1A17` | `#E6E3DC` | Sheets and popovers: `surface` by day, a step up at night (D166) |
| `surfaceRaised` | `#25231F` | `#DAD6CE` | Icon tiles, tracks, the Apple tile, disabled and neutral buttons |
| `separator` | `#2D2B27` | `#CFCAC0` | Hairlines, between rows and around cards |
| `bar` | `#35332E` | `#C6C1B6` | Chart bars, dashed empty slots |
| `chosen` | `#45423D` | `#EDEAE4` | The chosen segment of Apple's segmented control (`TollChrome`), never white |
| `label` | `#EEECE6` · `#F7F5F0` | `#1E1B17` · `#0F0D0B` | Text: 14.7:1 (dark) and 13.4:1 (light) on `surface` (light was the blue-grey `#1A1C20` until D167) |
| `hero` | `#EEECE6` · `#F7F5F0` | `#1E1B17` · `#0F0D0B` | Tonight's big time: `label` by day, Night's second text at night (D166) |
| `label2` | `#CAC2B6` · `#E2DBD1` | `#433D36` · `#332E28` | Secondary text: 9.8:1 and 8.4:1 on `surface` (dark was `#AAA69E`, Lc 54 on the page, until D166; light was `#4F5258`, 6.1:1, until D139, then `#3E4146` until D167) |
| `label3` | `#77736B` · `#8E8A83` | `#787167` · `#615B53` | Marks: 3.7:1 and 3.8:1 on `surface` |
| `accent` | `#E9B96E` · `#F2CD91` | `#744C0B` · `#5E3D09` | The one accent, as ink: links, glyphs, what is on, and the small filled marks that carry meaning (dots, pips, capacity bars, setup's progress, the home pin). 5.9:1 on the light `surface`, 5.3:1 on its `accentSoft` |
| `accentSoft` | accent @ 14% | `accentFill` @ 22% | Leading tiles, "on" backgrounds (light was the ink at 14%, khaki on the paper, until D167) |
| `onAccent` | `#1C1408` | `#F6F4EF` | Text on small amber ink (a dot): 10.1:1 and 6.9:1 |
| `accentFill` · `onAccentFill` | `accent` · `onAccent` | `#E2A854` · `#1C1408` | A filled amber area and its words: the main button, the night's bar on the strip, a chosen chip, the night picture, a switch's tint (D166). Light's is a honey a step deeper than Dark's amber, with dark words, 8.6:1 / Lc 62, its edge 1.8:1 on the page (light was `accent` · `onAccent` until D167) |
| `accentFillEdge` | `accentFill` | `accent` | A chosen chip's edge: amber ink in light, where the honey is 1.5:1 against an unchosen chip; the fill's own colour in dark and at night, so nothing shows there (D167) |
| `neutralFill` · `onNeutralFill` | `label2` · `bg` | `label2` · `bg` | Another block's bar on the strip, and its glyph (D166) |
| `ok` | `#86C9A9` · `#A3D9BF` | `#1F5C42` · `#174A35` | A number going the right way: 9.0:1 and 6.1:1 on `surface` (light was `#256B4D`, 4.4:1 on a tile, until D139) |
| `warn` · `warnSoft` | `#EE9E74` · `#F4B693`, @ 12% | `#A3241C` · `#861A14`, @ 12% | Over a limit; deleting. Always with its glyph and words: for deutan vision it and the light `accent` look alike (D166). 4.8:1 on the light `warnSoft` (light was `#8C3F1F` until D166) |

**Contrast** (WCAG 2 ratio / APCA Lc, dark · light, computed from the values above; tints over `surface`; APCA-W3 0.0.98G-4g, its sign dropped). Every word is 4.5:1 or more; `label3` is for marks, at 3:1 on the page and cards. Re-run the numbers when a token changes, and look at every screen that uses it. APCA targets (D166): text 1 Lc 90 or more, text 2 70 or more, text 3 55 or more, the accent and status colours 60 or more.

| Text | `bg` | `surface` | `surfaceRaised` | `accentSoft` | `warnSoft` |
|---|---|---|---|---|---|
| `label` | 15.8 / 95 · 14.3 / 92 | 14.7 / 94 · 13.4 / 88 | 13.3 / 93 · 11.8 / 80 | 11.0 / 90 · 12.0 / 81 | 11.8 / 91 · 11.1 / 77 |
| `label2` | 10.6 / 70 · 8.9 / 83 | 9.8 / 69 · 8.4 / 78 | 8.9 / 68 · 7.4 / 71 | 7.3 / 65 · 7.5 / 72 | 7.9 / 66 · 6.9 / 67 |
| `accent` | 10.4 / 69 · 6.3 / 74 | 9.6 / 68 · 5.9 / 70 | 8.7 / 67 · 5.2 / 62 | 7.2 / 64 · 5.3 / 63 | 7.7 / 65 · 4.9 / 58 |
| `ok` | 9.8 / 65 · 6.6 / 75 | 9.0 / 64 · 6.1 / 71 | 8.2 / 63 · 5.4 / 63 | 6.7 / 60 · 5.5 / 64 | 7.3 / 62 · 5.1 / 60 |
| `warn` | 8.7 / 60 · 6.2 / 72 | 8.1 / 59 · 5.8 / 68 | 7.3 / 58 · 5.1 / 61 | 6.0 / 55 · 5.2 / 61 | 6.5 / 56 · 4.8 / 57 |
| `label3` (marks) | 4.0 / 28 · 4.0 / 61 | 3.7 / 28 · 3.8 / 57 | 3.3 / 26 · 3.3 / 50 | 2.7 / 23 · 3.4 / 51 | 3.0 / 25 · 3.1 / 46 |

Short of the APCA targets (#307): light `label` on cards, tiles and tints (Lc 77 to 88); dark `label2` off the page (65 to 69) and light `label2` on `warnSoft` (67); the light `accent` and `warn` on `warnSoft` (58, 57); dark `warn` off the page (55 to 59). Paper's honey tint (D167) brought light `label2`, `accent` and `ok` on `accentSoft` up to their targets (72, 63, 64; they were 66, 58, 59). `label3` is for marks, so its Lc is shown but has no text target.

With Increase Contrast, the lowest of the five backgrounds (tints at their usual strength): `label` 11.4 / 95 · 12.3 / 77, `label2` 9.1 / 79 · 8.5 / 71, `accent` 8.3 / 73 · 6.2 / 64, `ok` 7.9 / 70 · 6.4 / 65, `warn` 7.1 / 65 · 6.1 / 62; Increase Contrast also strengthens the tints by 8 points, which takes light `label` to 10.6 / 69 and `warn` to 5.3 / 55 on `warnSoft`, as before D167. `onAccent` on `accent`: 10.1 / 69 · 6.9 / 84. `onAccentFill` on `accentFill` in light: 8.6 / 62, the same with Increase Contrast; the honey against the page 1.8:1, cards 1.6:1, tiles 1.5:1, and against `warn` 3.5:1 (the old fill was 1.0:1 against it). The sky's names are measured on the sky, below.

**Night** (D166), from the night's lock to its end, whatever the appearance. One value a token, with Increase Contrast's after a dot where it has one. Filled areas stay at 3% of white or less:

| Token | Night | Luminance | Use |
|---|---|---|---|
| `bg` | `#000000` | 0% | The page: the screen's pixels off |
| `surface` | `#100E0B` | 0.5% | Cards and rows |
| `sheet` | `#191612` | 0.8% | Sheets and popovers |
| `surfaceRaised` | `#221D17` | 1.3% | Tiles, tracks, neutral and disabled buttons |
| `bar` · `chosen` | `#2C2620` · `#362E25` | 2.0% · 2.9% | Chart bars, the grabber · the chosen segment |
| `separator` | `#5F5341` | a line | Hairlines |
| `label` | `#E8CCA5` · `#F9E0BB` | | Text 1 |
| `label2` · `hero` | `#CCB290` · `#DEC8A6` | | Text 2, and Tonight's big time |
| `label3` | `#AD977A` · `#C2AE91` | | Text 3: marks, and words of 20 pt and up only, never something needed at night |
| `accent` · `accentSoft` | `#EBA14B`, @ 14% | | Amber ink |
| `accentFill` · `onAccentFill` | `#3A2A16` · `#EEBF7C` | 2.6% | The main button (a dark amber panel, no edge), a switch that is on, and every filled amber area, with its words |
| `neutralFill` · `onNeutralFill` | `#332D26` · `#CCB290` | 2.7% | Another block's bar on the strip, and its glyph |
| `ok` · `warn` · `warnSoft` | `#79C6B5` · `#FD8168`, @ 12% | | Always with their glyph and words. #305's warning yellow `#E1C466` (Lc 72 on the page) has no use yet |
| `onAccent` | `#1C1408` | | On small amber ink |

Night's contrast (WCAG 2 ratio / APCA Lc; tints over `surface`). Targets: text 1 Lc 75 to 80, text 2 60 to 65, text 3 45 to 50, accent and status 54 or more; WCAG 7:1 or more for text 1 and 2, 4.5:1 for the rest.

| Text | `bg` | `surface` | `sheet` | `surfaceRaised` | `accentSoft` | `warnSoft` |
|---|---|---|---|---|---|---|
| `label` | 13.6 / 78 | 12.5 / 78 | 11.7 / 77 | 10.8 / 76 | 9.9 / 75 | 10.6 / 76 |
| `label2`, `hero` | 10.3 / 63 | 9.5 / 63 | 8.9 / 62 | 8.2 / 61 | 7.5 / 60 | 8.0 / 61 |
| `label3` | 7.5 / 48 | 6.9 / 48 | 6.4 / 47 | 6.0 / 46 | 5.5 / 45 | 5.8 / 46 |
| `accent` | 9.7 / 60 | 8.9 / 60 | 8.4 / 59 | 7.7 / 58 | 7.1 / 57 | 7.6 / 58 |
| `ok` | 10.6 / 64 | 9.7 / 64 | 9.1 / 63 | 8.4 / 62 | 7.7 / 61 | 8.2 / 62 |
| `warn` | 8.5 / 54 | 7.8 / 54 | 7.3 / 53 | 6.8 / 52 | 6.2 / 51 | 6.6 / 52 |

`onAccentFill` on `accentFill`: 8.1 / 68. `onNeutralFill` on `neutralFill` (a glyph): 6.7 / 58. Increase Contrast: `label` 12.0 / 87 or more, `label2` 9.4 / 72, `label3` 7.1 / 57. `warn` is short of Lc 54 off the page, by 1 to 3 (#307).

Your sky (D79) is the same night in both appearances; only the land under it follows light or dark. Your sleep opens onto it: full bleed under the status bar, about the top 45% of the screen at every text size, "Your sleep" set on it in the sky's `text`, and "N nights locked" with its moon on the land just under it. Its colours are `SkyColor` (`TollUI/Tokens/SkyColors.swift`):

| Token | Value | Use |
|---|---|---|
| `palette(.evening)` | `#0B0606` → `#1A0D10` → `#2E1616` → `#46261F`, glow `#E9B96E` @ 42% | Opened from 4 pm: an ember dusk, the app's name (warm since D150) |
| `palette(.night)` | `#08060A` → `#150C16` → `#24132A`, glow `#4A2A44` @ 35% | Opened from 9 pm: plum, almost no glow |
| `palette(.morning)` | `#0A0707` → `#181012` → `#3A2422` → `#644840`, glow `#D9B8A4` @ 45% | Opened from 5 am: rose-brown with a pale peach first light |
| `star` · `line` · `newest` · `text` | `#EEECE6` · `#706760` · `#E9B96E` · `#EEECE6` | Lit stars before their B–V tint · figure lines · the newest star · words on the sky |
| `palette(_).name` | evening `#DCD3CA` · night `#B0A79F` · morning `#EEECE6` | Constellation names before a tap: each light's faintest warm grey that keeps placed names at least as legible as D139's (D150). Measured behind every placed name in full-size wordless renders at 30 and 100 nights in each light, 180 in the morning, and the poster (the brightest tenth of the sky around each): evening 5.0:1, night 6.2:1, morning 5.2:1 at the worst, against 4.8, 6.0 and 4.4 for D139's colours on the blue sky, measured the same way |
| `lineBright` · `nameBright` | `#B0A79F` · `#EEECE6` | Lines and names a tap brought forward |
| `dust` · `moon` | `#ECE0D2` at 7–35% · `#F1EEE4` | The fixed dust and the Milky Way · the moon, its earthshine at 10% |

- **Light:** three fixed palettes by the hour the screen opens (`TollConfig.sky`), with nothing moving between them. A vertical gradient, a warm near-black at the top through ember, plum or rose-brown (D150, the same family as Tonight's sky), and a low elliptical glow from the horizon's middle.
- **Land:** a low, gentle hill line in the page's own `bg`, with a fainter ridge (`bg` at 32%) behind it. Abstract: no houses, trees or home.
- **Atmosphere:** a fixed, seeded dust of tiny faint points (`SkyDust`), about half of them gathered along a soft diagonal Milky Way, which is two blurred strokes. None of it is a catalogue star; unlit stars are never drawn.
- **Stars:** lit stars only, sized by magnitude with a soft radial halo and tinted subtly by their real B–V (`StarColour`, 38% over `star`, so warm stars stay apart from the newest star's amber). Lines are thin `line`, stopping 3 pt short of each disc. A completed figure's name sits beside it in small spaced capitals in its light's `name`, under or over the figure, wherever it covers no other name or star; where neither side is clear it is left off, as a chart declutters (VoiceOver names every one). Incomplete figures have none. Lines stay faint so the sky reads as a sky, and names are as faint as their light allows while still legible (D139); a curious tap brings them forward (`SkyFocus`). A tap on the open sky (not within 22 pt of a lit star) brightens every name to `nameBright` and every line to `lineBright`, and another fades them; the empty sky has nothing to brighten. A tap within 22 pt of a lit star opens its night in a system popover and, while it is open, brings that star's own figure forward the same way (only its lines, if it is incomplete). Nothing is kept: Your sleep is faint again each time it appears. VoiceOver's sky element says every name, and its double-tap does what a tap on the open sky does, with the hint "Double-tap to show the names." Names never sit on the land.
- **Moon:** last night's real phase in the upper right, lit on the correct side for the night's place, the rest in a faint earthshine, with a halo that grows with the lit fraction.
- **The newest star** is `newest` with a stronger halo until the next night starts.
- **One renderer** (`SkyScene`) draws Your sleep, the landmark tile and the shared 1080 × 1920 poster (the evening light over dark land, the moon, named figures, "30 nights locked", the date small and a small wordmark).

Tonight's sky (D144, D145) is a deep warm dusk, plum to ember, made from the app's own warm tones (the page's warm near-black, the amber accent), so it keeps the app's warm, easy look (founder, 11 Dec: warm, not blue). Your sleep keeps its own night sky; the two tabs share the stars, Your sky's dust and where the sky sits, not its colour. It is drawn in Dark and inside the night's hours; Light has none (D167): there Tonight's words stand on the plain page, which a pale wash over paper only stained (it read darker than the page and turned toward red). It runs under the status bar behind the bar and the state, holds its last colour to 45% of the screen (where Your sleep's sky meets its land) and is the page's `bg` by 70%, so cards and the strip sit on the page as before. Its colours are `TonightSkyColor` (`TollUI/Tokens/TonightSkyColors.swift`); heights are shares of the screen:

| Light (by the hour Tonight opens) | Dark: warm stops | Dark: nebula |
|---|---|---|
| Day, 8 am to 4 pm | `#1D1814` 0 → `#171310` 38.5%, a dim warm grey-brown, a faint few stars | `#3A2C20` 20% |
| Evening, from 4 pm | `#0B0606` 0 → `#1A0D10` 18.9% → `#2A1410` 33.3%, ember | `#5A2618` 17% |
| Night, from 9 pm | `#08060A` 0 → `#150C16` 22.5% → `#20121C` 45%, plum | `#44203A` 21% |
| Morning, from 5 am | `#0A0707` 0 → `#181012` 20.3% → `#241614` 36%, rose-brown | `#4E2A20` 17% |
| Stars and dust | a warm white `#F2E6D4` (Your sky's are `#EEECE6`); Your sky's dust where it lies on Your sleep | |

- **Stars** (`TonightSky`): round points 0.8 to 1.6 pt in radius at 45% to 85% opacity in all, about one in ten a quarter larger with a very soft glow (3.5 radii, 22% at its centre). By day in Dark, the first six at a quarter of their light. Your sky's dust (`SkyDust`) lies where it does on Your sleep, in Dark. None under the status bar, none within 10 pt of a word or control Tonight marks (`keepsSkyClear`), and they fade with the sky into the page. Your sky's stars, drawn whole with a halo and joined by lines, stay clearly the brightest (in the renders at 100 nights, Tonight's brightest pixel is 174 of 255, Your sky's 239).
- **Nebula** (D145, quieter since the founder's 11 Dec): one small soft cloud of a deeper ember or plum, high on the right (centred 74% across and 11% down, radius 26% of the width), well above the state; behind the stars, over the gradient. At its heart it is about 1.05 times the sky's luminance around it, and it shows (1% brighter or more) over about 7% of the sky: a faint tint seen when looked for. It thins to nothing around each word and control (a soft hole 22 pt beyond each, blurred), so its colour never sits behind text, and fades with the sky. It drifts (§2.5).
- **Text on it** (WCAG 2, the least favourable sky pixel 2 to 8 pt around each line of the state, at 1 to 100 nights, whatever the nebula's place): `label` 14.6:1, `label2` 7.1:1, `accent` 9.6:1, `label3` marks 3.7:1 or more (warm, 11 Dec). So every word keeps §2.3's floors; `label2` is closest, at the evening's held ember. In Light the words are on the page, at the table's ratios (light's wash, until D167, had taken the accent from 6.3:1 toward a tile's 5.7:1).
- **Inside the night's hours** (D166) Tonight's words are Night's and the page under the sky is black. Two skies, for the founder to choose (`sky.tonightBlackAtNight`): (a) the hour's warm night sky as above, giving way to the black page, Night's words on its brightest held colours measuring `label` 11.3:1 (Lc 77), `label2` 8.6:1 (61), `accent` 8.1:1 (59) or more; (b) true black with the stars alone, no gradient, dust or nebula. (a) is drawn until the founder chooses.
- **Gone** in Light (D167) and with Increase Contrast or Reduce Transparency, and hidden from VoiceOver. A pull past the top in Light shows the page. While Dusk is off there is no nebula; the gradient, dust and stars stay.
- **Also behind Dusk's first screen and Ready** (D156, D165; Welcome until D165): the first screen on the evening at any hour, with a first sky's stars; Ready on the sky Tonight opens with after Done. Same layer, same rules, so in Light both are the plain page (D167); in Dark their words, higher on the screen than Tonight's state, measure `label` 14.7:1 or more, `label2` 7.1:1.

Dawn (D123) is a sunrise on a screen that is the room's only light, the same in both appearances. Its colours are `DawnColor` (`TollUI/Tokens/DawnColors.swift`):

| Token | Value | Use |
|---|---|---|
| `night` | `#000000` | The dark part: true black, so an OLED screen's pixels are off (not the page's near-black) |
| `ember` · `amber` · `daylight` | `#6E160A` · `#E88A2C` · `#FFEBCC` | The rise's stops by warmth 0, 0.5 and 1 (`DawnColor.light(_:)` mixes between them): deep red, amber, warm white |
| `dim` | `#C08770` | Words after a tap, on black: 6.9:1 (Lc 45), read without lighting the room (`#A0705C`, 5:1, until D166). During the rise they sit on a patch of `night` at 85% |
| `ink` | `#3A2414` | The morning's time and Done on `daylight`: 12:1 |

- **The glow** rises from the bottom edge, solid to half its height and fading to nothing at its edge, while the whole screen takes the colour late (the rise's share to the fourth power), so its top stays dark while the glow climbs and the end is `daylight` edge to edge. The colour stays deep red for the first minutes and is amber two thirds of the way in (`dawn.warmthCurve`). Reduce Motion draws the colour evenly over the whole screen instead.

All text ≥ 4.5:1 in all three palettes; Increase Contrast takes text and the accent further. The sky keeps its own values, so its names stay 4.5:1 on every light, before a tap as after (D89, D139). Appearance: Dark (default) · Light · Match iPhone, in Settings.

### 2.4 Shape and depth

Radii: card 18 (maps too), button 27 (a capsule at its 54 pt; taller at the accessibility sizes, it keeps 27 so its words clear the ends, D160), field 12, chart bar 6; tiles 8/10/11/12/13 by size (`TileSize`). The main button is the only control made a capsule for iOS 26. Small controls are rounded boxes, never capsules, where a capsule's ends would take a larger share of what they cover (the founder, D160, D162): 44 pt ones at `chip` 10 (the home and place sizes, the pause's choices, Dawn's Hold to leave, the sleep times' time buttons), the quiet buttons and the free nights' pill, about 30 pt, at `tag` 8 (Pause, Lock again, Before bed, "Lying awake?", Start Dawn), Appearance's track at 9 and its chosen segment at 7. Large buttons are capsules: the main button and Dawn's Done. The purchase's two options (D163) are cards, at the card's 18 pt, with a 1 pt `separator` edge, 2 pt `accent` when chosen (plus subtle radial top-leading amber illumination, D168). Labels drawn on the map and thin bars (the capacity bars, Health's line) aren't controls and keep their round ends. **Light on surfaces (D168):** a card is lit from above: a lighter 1 px top edge, a faint sheen over its top and a soft shadow, warm in Light and dark in Dark. The light is fixed; it doesn't answer a tilt (D169). Light's page has a faint paper grain. The main button's accent has the same top light, and in Dark a slight warm glow beneath. With Increase Contrast there is none of this. At night (D166) everything is flat: black page, cards a step up (`#100E0B`), sheets and popovers a step further (`sheet`, `#191612`), and tiles above them (`#221D17`), each no brighter than 1.3% of white, with no shadow, glow or highlight. Apple's own controls (sheets, wheels, segmented control, back button, alerts, the block screen) keep Apple's shape; we match colour and content.

### 2.5 Motion and haptics

Motion explains where things came from and where they went. It never celebrates, never loops, never asks to be noticed. Motion uses critically damped springs with no bounce (SwiftUI's `.smooth(duration:)` and `.snappy(duration:extraBounce: 0)` for tactile presses, `Motion` in TollUI), at four perceived durations: 180 ms (tactile press compression), 200 ms (state changes), 300 ms (things moving), 450 ms (first appearance). A spring starts at once, never overshoots, and a tap mid-way turns it back from where it is, at the speed it has, instead of restarting. Each animation is scoped to the value that changes (`.animation(_:value:)` on the view that shows it), so nothing else animates with it. Reduce Motion replaces every move or scale with a crossfade of the same duration, drops a press's scale, and holds the nebula and the stars still; numeric transitions stay. **If a transition is not in this table, there is none.**

| Moment | Motion |
|---|---|
| Setup step push | The system navigation transition. The progress segment fills left to right over 250 ms as the new screen lands. |
| Returning from the system picker | Chosen items are already listed; they fade in and rise 6 pt with a 40 ms stagger, once. The same for the icons that arrive in a block editor's Apps row (#110); those there when the editor opened stay still. |
| A permission row changes | Its status text crossfades 200 ms. |
| Status state line changes | Crossfade 200 ms. Numbers in it use `numericText`, 300 ms. |
| A pip empties or fills | Crossfade 200 ms (#72). |
| Door sheet opens or closes | System sheet. |
| Tonight's strip: a segment's snippet opens or closes | System popover (a system sheet at accessibility sizes), D75. A pressed segment or pill dims at once, with no motion. |
| Door: choosing → waiting → open | Content crossfades inside the sheet, 300 ms in all: the old fades at once, the new comes in after the first 100 ms, so the two barely overlap (`Motion.pageSwap`). The sheet does not move. |
| Countdown | `contentTransition(.numericText(countsDown: true))` each second; the colon never blinks. |
| The pause's bar (waiting, open) | None of its own: it steps with its countdown once a second. A continuous fill would move the whole time the sheet is open (#151). The same with Reduce Motion. |
| Before bed: a page opens, or goes back to the choices | As the door's states (`Motion.pageSwap`); the sheet does not move. The tone's page swaps Stop for Done with a 200 ms crossfade when the tone ends. |
| Before bed: breathing without sound (D140) | Nothing on screen moves. A slow haptic swell rises through each in-breath, eased as the breath is (`Breath.swells`), and nothing through each out-breath, for the breath's minutes; the last swells fade with the tone's own fade. Only while Dusk is in front, since iOS plays haptics only then; it ends when Dusk leaves the screen. "Without sound" and "Use the tone" swap the words and the Stop glyph with the page's 200 ms crossfade. The same with Reduce Motion. |
| Purchase: the offer becomes an outcome, or back; a restore's small sheet goes from "didn't answer" to "No purchase found" on Try again (#201) | As the door's states (`Motion.pageSwap`); the sheet does not move. |
| Regret line expires | Fades out 200 ms; nothing else moves. |
| A card or note arrives or leaves (Tonight, the block editor) | Fades 200 ms in place; nothing else moves. |
| A confirmation ("Heads-up on", "Dawn is on") or the note after "Not now" leaves on its own (D137) | After `band.fadeSeconds` (6 s) on screen it fades out over 200 ms in place, as any card leaving; nothing else moves, and what the band holds next fades in the same way. While VoiceOver runs it doesn't leave on its own: it goes when Tonight is left. The same with Reduce Motion, since it's already a fade. |
| Last night's card opens or closes | One surface grows up from its row, or shrinks back to it, over 300 ms, with its content clipped to it; the header rides its top edge. Content fades in after the first 100 ms and out at once: the details, the row's outcome and "OK". Its chevron turns half a turn on the same curve (`chevron.up` becomes `chevron.down`). Nothing else moves. A card above the row in Tonight's band fades out over 200 ms in place as it opens, and back in as it folds; it keeps its place, and the open card grows over its room. With Reduce Motion, a 200 ms crossfade, the chevrons included. |
| Your sky's newest star (D79), the first time Your sleep shows it | The star brightens from nothing over 450 ms (`firstAppearance`); then each line it adds draws from the star it joins over 450 ms, a trimmed path. Once. Reduce Motion: the star and its lines crossfade in 200 ms. Nothing twinkles, pulses or loops; a landmark line arrives with last night's card. Not when Tonight's row has already shown it (D155): then it is simply there. |
| Last night's star on its folded row (D155): the first morning and landmark mornings | The star beside the chevron brightens from nothing over 450 ms (`firstAppearance`), once: the first time the star is shown anywhere, on this row or on Your sleep (one count, `dusk.sky.seen`), and never again for that night. Nothing else moves, and nothing marks it: no glow, scale, pulse or loop. It fades with the row's status as the card opens. Reduce Motion: it's simply there. Its tap opens Your sleep at the sky, where the star is already drawn |
| Your sky: a star's night opens or closes | System popover (a system sheet at accessibility sizes), as Tonight's strip. |
| Your sky's names brighten or fade (a tap on the open sky) | Crossfade 200 ms. A star's figure, while its night is open, the same. Nothing dims them on its own. |
| Pulling Tonight or Your sleep past the top (D154, the founder's request), or Welcome and Ready where they scroll, at accessibility sizes (D156) | The gap the pull opens above the sky's edge is more sky, in its own top colour, never a flat band. Two layers of its stars come down into it at their own depths as the pull opens it: the far one at 35% of the pull, the near one at 70%, while the edge comes down with all of it (`Overscroll`, `sky.overscroll*`), so the space above has depth. It follows the finger and iOS's own bounce; nothing moves on its own. With Reduce Motion both layers come down with the edge, so the sky just goes on above, still. Light's Tonight has no stars there, only its wash; Increase Contrast and Reduce Transparency leave Tonight's page as before |
| Tonight's nebula (D145, the founder's request; quieter since 11 Dec), on Tonight and on Welcome's and Ready's sky (D156) | In Dark, one small soft cloud of the hour's colour high on the right, behind Tonight's stars, drifts round a slow loop, at most 8 pt across and 5 pt down over 80 s, under a point a second (`TonightNebula`, `sky.tonightNebula*`). Moved, not redrawn, 10 times a second. It never twinkles, pulses or fades, and nothing else moves with it. It holds still where it is while a lock is on (D155: any block on, from its start to its end, a pause included; `TonightSky.locked`), with Reduce Motion, in Low Power Mode, while Dusk is off (where there is none), whenever its screen isn't on screen, and in Light, whose sky is a still wash. Its own clock stands while it holds, so a redraw never nudges it and it goes on from where it stopped. So in the evening it drifts, and in bed, where Tonight is glanced at, nothing on it moves unless touched |
| Tonight's stars, when the phone tilts (D169, the founder's request), on Tonight and on Welcome's and Ready's sky | In Dark, the sky has depth behind the words: the stars shift against the tilt, the dust at most 6 pt, the faint stars 4 and the few glowing ones 2 (`SkyTilt`, `sky.tonightTilt*`). They follow over about 200 ms and settle back over a few seconds once the phone is still, so however it's held is their place. Each layer is drawn once and only moved. The gradient, the nebula, the words and the cards don't answer, and no star comes behind a word. The stars hold still whenever the nebula does: a lock on, Reduce Motion, Low Power Mode, Dusk off, Light, or not on screen; they ease back over 300 ms as that starts |
| A button is pressed (D168) | It shrinks slightly, to 97.8% (the main button) or 98.5%, over 180 ms, and returns on release. Reduce Motion: no scale. |
| Setup's Done | Ready crossfades to Tonight over 450 ms on the same sky, so only the words change (D156, #294). |
| Dawn: Hold to leave | Its button fills left to right while held, with the countdown. |
| Your sleep: the range changes | Its numbers use `numericText` and its chart crossfades, 200 ms; the sky and the week above don't move. |
| Your sleep's bar as the sky scrolls under it | None: it takes the page's colour at once. |
| Blocks' folded group opens or folds (#110) | Its rows fade in after the first 100 ms as the card grows to them over 300 ms, and fade out at once as it shrinks; "New block" and the card's edge ride the same curve. The chevron turns half a turn on it. Nothing above moves; the limits stay pinned. With Reduce Motion, a 200 ms crossfade, the chevron included. |
| Dawn: dark (D123) | None. Black at the lowest brightness; nothing is drawn. |
| Dawn: a tap shows the time | Fades in 200 ms; after 10 seconds fades out over 450 ms. "Hold to leave" counts down with `numericText` while held; letting go puts the words back with a 200 ms crossfade. |
| Dawn: the rise | Driven by the clock, never by an animation: over the 30 minutes before the night ends, a glow rises from the bottom edge and the screen warms from deep red through amber to warm white, while the brightness climbs to full. Redrawn every 2 seconds, in steps too small to see. Once a night; it never loops, pulses or reverses. Reduce Motion: the whole screen warms evenly, with no glow rising. |
| Dawn: the phone turns while words show (#207) | None. The tap's or the morning's words take the new stand at once, upright; the black and the glow don't turn. |
| Dawn: See it (Settings) | The same rise, compressed into 15 seconds, then the screen goes back with the system push. |
| Settings | System list and pushes. |
| Block screen (system) | None of ours; Apple animates the shield. |
| The Lock Screen widget and the pause's Live Activity (D159) | None of ours. iOS shows, changes and removes them with its own transitions; the activity's countdown is iOS's timer text (`Text(timerInterval:)`), counting from the wait's start to the apps locking again in every phase, the same with Reduce Motion. |
| The Night palette comes or goes (the lock's start or end, D166) | None. At the minute it changes the screen is drawn in the other palette, in place; nothing moves. |

Haptics: `.light` when the door's wait starts and when it ends; `.warning` before something that cannot be undone; `.selection` on picker changes; `.success` when a purchase or a restore is confirmed by the App Store, Dusk's one significant completion, and never for Ask to Buy waiting, "No purchase found", a refusal or no answer (D157, `PurchaseOutcome.succeeded`, `RestoreOutcome.succeeded`); and breathing without sound's swell, which the person chose and which is the breath itself, not feedback (D140, TollData's `BreathFeel`). Nothing else. Each one follows something the person did with Dusk in front.

- **No haptic at night except what the person starts** (D157). Nothing Dusk decides on its own buzzes: a lock starting or ending, a heads-up, an Ask to Buy approval arriving later, Dawn. At night the only haptics belong to something the person started, while Dusk is in front: the pause they asked for (its wait starting and ending), a picker they turn, and breathing without sound, which they start and can stop.
- **No sounds of its own** (D157). Dusk has no UI sounds: no taps, chimes or alerts, and its notifications ask for no sound (`.alert` only). The only sound is one the person starts, the breathing tone (D80), which uses the playback category (`BreathTone`), so it plays as the person asked, through the silent switch and with the screen locked, and stops when they tap Stop (a short fade, never a click) or fades away at its end.

Never: confetti, pulsing, looping, twinkling, parallax outside the sky (inside it: the pull past the top, D154, and the stars' answer to a tilt, D169, both at the founder's request), rings that fill, typewriter text, shimmer, or any motion on the block screen.

### 2.6 Iconography

SF Symbols, monochrome, outline. **One symbol per concept, one concept per symbol** (#72), named in `TollSymbol` (`TollUI/Tokens/Symbols.swift`); no feature types a symbol string. App icons come from the system (`Label(token)`), never drawn by us. No coloured icon circles: tiles use `accentSoft` or `surfaceRaised`.

| Concept | Symbol |
|---|---|
| Sleep, a night · the night's end (waking) | `moon` · `sun.max` |
| The buffer after waking (#144) · apps open again, where the lock ends, and Settings' What stays open at night (D140) · Apple Health, also its row in Settings (D140) | `sun.haze` · `lock.open` · `heart.text.square` |
| Personal timing (#171): its offer, its switch in Settings › Sleep, and Tonight's line when this week's start isn't the person's own | `arrow.left.and.right` |
| A "Never mind" tap ("You closed a locked app") · a personal best | `iphone.slash` · `arrow.up.to.line` |
| The heads-up before the night (the one notification, D68) | `bell` |
| Dawn (D123): its offer, Start dawn, Settings › Dawn, last night's line · its reminder at bed · See it | `sunrise` · `bell.badge` · `play` |
| Dawn's start sheet: charging · unplugged with enough · too low to start · the phone kept awake, facing the person · no sound, the person's own alarm (wake's glyph, D134) · other apps' notifications kept off | `battery.100percent.bolt` · `battery.75percent` · `battery.25percent` · `iphone` · `alarm` · `bell.slash` |
| Before bed's helpers (D80): the capsule and its card (the gap's own glyph; the same capsule asks "Lying awake?" from bed until wake, D138) · tomorrow's list on paper · the breathing tone · the word game, eyes closed · the tone playing · stopping it · breathing without sound, felt (D140) · stopping it | `moon.haze` · `pencil` · `wind` · `eye.half.closed` · `speaker.wave.2` · `speaker.slash` · `iphone.radiowaves.left.and.right` · `stop.circle` |
| Another block | its kind: `book`, `briefcase`, `bolt`, `ellipsis` |
| The block screen's picture (D58, D127): the block that's on, over the week's pauses as dots · nothing on, or the state unread | its kind's symbol · `moon`, with no dots when the state is unread |
| **State:** blocked now (also the hours apps were locked, D75) · starts later · away · off (the free nights ended, or a block switched off; never a pause glyph, D70) · nothing can block · working with less (While Using) · waiting for Always | `lock` · `clock` · `figure.walk` · `power` · `exclamationmark.triangle` (warn) · `location.slash` · `hourglass.bottomhalf.filled` |
| A pause (the code's door and unlock, D67) · its wait | `pause` · `timer` |
| Apps on a blocklist · a block's hours | `square.grid.2x2` · `clock` |
| Home · another place · no place (anywhere) | `house` · `mappin` · `globe` |
| Current position, the Location permission · Precise | `location` · `scope` |
| Screen Time · weekends differ · wake time | `hourglass` · `calendar` · `alarm` |
| Done (also a block's hours that have ended today, on the strip's snippet, D75) · purchased · failed · the App Store didn't answer · waiting for approval · nothing found · a purchase that couldn't be confirmed (#202) | `checkmark` · `checkmark.seal` · `xmark` · `wifi.slash` · `person.badge.clock` · `magnifyingglass` · `seal` |
| Monthly (D163) · Manage subscription · Apple couldn't renew it · one of the purchase's options, chosen or not (a tick in the ring, with an amber edge, never colour alone) | `repeat` · `creditcard` · `creditcard.trianglebadge.exclamationmark` · `checkmark.circle` · `circle` |
| Leaves for iOS Settings, or the app for a web page (the purchase's Terms of Use and Privacy Policy, D163) · privacy | `arrow.up.forward.app` · `hand.raised` |
| Changes can't be saved until Dusk is updated (an older build read the file, #140) | `exclamationmark.arrow.triangle.2.circlepath` |
| Insights (the trends' empty note, the timing sheet's slow answer) · Settings · add · delete · forward | `chart.bar` · `gearshape` · `plus` · `trash` · `chevron.right` |
| Your sky: the Your sleep tab, which opens onto it, and last night's star on Tonight's folded row on the first morning and landmark mornings (D155). A five-pointed star, so it reads apart from Tonight's moon in the tab bar | `star` |
| Last night's folded row opens (upward) · the open card folds back (down to its row). A chevron points the way what it opens goes: Blocks' folded group points down, and turns up once open (#110) | `chevron.up` · `chevron.down` |
| Share Your sky's picture (landmark mornings only, D79); the testing log's night records | `square.and.arrow.up` |
| Settings' App and Help rows (#168): appearance · the free nights (beside their segments) · restore · how it works · sleep help (D134) · contact · the activity log | `circle.lefthalf.filled` · `gift` · `arrow.clockwise` · `questionmark.circle` · `stethoscope` · `envelope` · `list.bullet.rectangle` |
| Your sleep's measures (#88): asleep (Health's sleep, falling asleep) · time asleep · how steady · reaching for a locked app. Dusk's stand-in keeps `iphone.slash` (phone down by); its record keeps `lock` (Locked on time, D171) | `zzz` · `bed.double` · `metronome` · `hand.tap` |
| The nights' dots (D138): a night that was due and didn't lock (in a hollow dot) · a night that locked with no sleep in Apple Health (cut out of the filled dot, in `onAccent`) | `lock.slash` · `heart.slash` |
| A change against the person's own first nights: the way the measure improves (with `ok`) · the other way · about the same | `arrow.up.right` · `arrow.down.right` · `equal` |

**State has a glyph, in the same place,** placed by §1.1's rule for state glyphs. On Tonight, with a time it is small and inline before the eyebrow (`StateLine`); with none it stands alone and large over the eyebrow (`StateMark`): 26 pt with no night ("Your night"), 64 pt in the big time's stead when nothing will block (off, Screen Time off), never with a second copy of itself (#74). No tile: a filled tile reads as a button. It grows with Dynamic Type (the 26 pt one to twice its size, the 64 pt one to half again), as every glyph beside words does (`tollGlyph`, #124), except glyphs drawn inside fixed geometry (the strip's bars, the nights' dots) and the gear. The hero's line carries what comes next as a glyph: the place (`house`, `globe`), the home away waits for, and while paused the `lock` that comes back. In a week personal timing holds a start other than the person's own, the reason takes the minutes-before-sleep line, led by `arrow.left.and.right`, all in `label2`, so it is quieter than the line it replaces and the time never moves (#171, D105). Elsewhere the glyph sits before the eyebrow (`StateLine`) and with the word on every row and status value (`StatusValue`); Every Settings row leads with the tile of what it is about: "Is everything working?" what it checks, App and Help what each row opens or does (#168); the free nights also show their segments. **The eyebrow says what the big time means** (D75): "Apps lock at", "Apps locked until", "Paused until", "Night ends at"; never "Tonight" alone. **Tonight's strip is the whole day** (D75), from the night's end to the same time tomorrow: the night is a 24 pt amber bar with its moon, the buffers before sleep and after waking the same height either side of it at true scale, striped and each split from it by a 2 pt notch (#144), other blocks are 14 pt grey bars with their kind's glyph (shorter and a different symbol, never colour alone), solid while on, outlined before, faint once over, dashed when nothing will block; a 2 pt line marks now; hours every six on the clock. Each segment is a button at least 44 pt wide (segments too close to tap apart share one); its snippet shows the block's tile, state, hours, apps, place and "Edit ›". Last night sits at the strip's start, where it ended: a faint amber stub with its moon until the next night starts; a tap opens last night's card in the popover. Each morning until noon (after a night that ended past noon, `band.lastNightHours` after its end, D140), last night also sits in Tonight's band folded to one row, as light as a card can be: the moon and "Last night", the outcome as a glyph and a few words (`lock` "Locked 8 h 45 m", `figure.walk` "Away, nothing locked", `hourglass` "Screen Time was off", or a landmark's line), and `chevron.up`, since the card opens upward. The whole row is one button; it opens into the full card, which grows up from the row with its bottom edge kept above the strip, its header folding it again with `chevron.down`, and "OK" beside that chevron. It is folded each time Tonight appears. When a card is due too (`TonightBand`), the card sits above the row and the row stays nearest the strip; while last night is open the card fades out, so nothing is pushed into the state or covered. Setup's and Blocks' night picture keep the night-only strip. **Counts are shapes** (`Pips`): the week's pauses as dots wherever they're shown; the blocks' limits as bars (`CapacityBar`: the 40 apps and sites, the 8 time windows); nights as the nights' dots (`NightDots`: Your sleep's week, last night's seven, and the pauses' week when none are left), where a night that didn't lock and a night with no sleep in Apple Health each have their own mark and, under the dots, one line of words when shown (D138); segments for the free nights only (#129). A break in last night's bar that was a pause carries the `pause` glyph over it; a time away carries none (#124). **Trends are shapes** (#88): each of Your sleep's measures draws its last 14 nights as dots (a time, earlier higher, as a day reads down) or bars (an amount), with the first nights' level dashed across it and the last week's solid over its own nights (a band for how steady); which way it went is a glyph beside its sentence, never colour alone. A row Save is still waiting for has a dashed tile (`EmptyTile`). **A block's line is facts, each led by its glyph** (`FactLine`, #110): the house, pin, globe or hourglass for where, the clock for the hours, the grid for the apps, the calendar when weekends differ, the trash or clock for a change held until it ends; the editor's Apps row shows up to three of the apps' own icons. A block switched off (#161) has its own shape on Blocks, never colour alone: a dashed tile, as the strip dashes what won't block, its title in `label2`, and `power` with "Off"; in its editor the switch's tile is `power`, amber while on, and inside the block's hours the switch is dimmed with a line saying when it can change. Past three other blocks, Blocks folds them into one row (`rectangle.stack`, "4 other blocks", the kinds' glyphs or the one that's on with its lock), which opens on a tap and by itself while one is on. **Actions look like actions:** a screen's main action is a button, never a text link (Pause on Tonight is the exception: a quiet grey button by the dots, D61, D67, D162, and "Lock again" in its place while a pause is open; "Before bed" in the gap is a second one under them, D80, and "Lying awake?" in its place from bed until wake, D138); links that act carry a glyph (`See all ›`, `+ New`, the free-week pill's `›`, D75); anything tappable dims while pressed (`tollPressable`); anything that leaves for Settings carries `arrow.up.forward.app` (`SettingsLink`). **An answer reads apart from its offer** (#160): after the heads-up's "Turn on", the band's card keeps the bell, its tile turns amber (on) and a tick leads its title, with the time it comes and one quiet "OK"; refused in iOS's prompt, its one link carries `arrow.up.forward.app`. **The buffers' minutes are bars** (#168): in the time-around-sleep sheets each value has a striped bar beside it at the night picture's scale, so tonight's 30 and the 60 it grows to read apart without digits. **Notes have a severity** (`NoteCard(severity:)`): info, degraded (`location.slash`), broken (`exclamationmark.triangle` on `warnSoft`).

## 3. Buttons

- `PrimaryButton`: full width, 54 pt, 16 pt corners, 17 semibold. Tones: `accent` (one per screen; `accentFill` with `onAccentFill`, a dark amber panel at night, D166), `neutral` (`surfaceRaised`, `label`: "Choose again", "Cancel" while waiting), `warn` (`warnSoft`, `warn`: "Delete block" in its sheet). Disabled: `surfaceRaised` with a `label3` title.
- `QuietButton`: text only, 44 pt hit area, 15 medium in `label2` ("Not now", "Cancel", "Restore purchase"); accent links are 15 semibold.
- `DestructiveQuiet`: trash symbol and text in `warn`, 15 semibold: "Delete block".

## 4. Accessibility

- Dynamic Type to AX5. Lines wrap, never truncate; the countdown caps at AX2. Checked on the iPhone SE at AX5 as well as the newest iPhone: the smallest screen with the largest text is where cuts show first.
- VoiceOver says what a picture means, not only what's in it (D157), in words from `Copy`, built and tested in TollCore:
  - **Your sky** is one element: the nights, the figures complete, and the figure being drawn with its stars so far, never a total, as the picture shows none (D79) ("Your sky. 23 nights locked. The Big Dipper, Cassiopeia and the Little Dipper complete; Orion has 4 stars so far."), with the figure last night's star completed while it's new ("Last night's star completed Orion."). The figures complete are named while there are 4 or fewer, then counted ("14 constellations complete.", "All 23 constellations complete."). The names are the ones the sky sets beside its figures (`Sky.spoken`).
  - **Tonight's strip** says the night in one sentence, with the lock's own times, before its parts ("Tonight, apps lock at 10:15 pm and open at 7:15 am.", `DayTimeline.summary`); then "Now, …" and one element per segment.
- VoiceOver: every control has a label; the countdown is spoken in 30 s steps and announced every 30 s, never every second; Status's lines read as one sentence each. A pause is announced when its wait starts ("Wait started. Opens in 1 minute.") and when the apps open ("Paused. Locked apps are open until 11:51 pm.", or "Study paused. Apps locked during Study are open until …"), with or without its sheet on screen (D139). A time row reads as its title and time ("Fall asleep, 10:30 pm"), never "Time Picker".
- Nothing that someone needs to read leaves on a timer while VoiceOver runs: Tonight's fading confirmations (D137) and Dawn's tapped words (D139) stay until the person moves on.
- Colour never carries meaning alone.
- Contrast and Increase Contrast variants for every text token (§2.3 has the ratios). Touch targets ≥ 44 pt, our own small controls included: Appearance's segments keep their 32 pt track but answer a 44 pt touch, and the block editor's day chips answer over their share of the row, 44 pt or more on a 375 pt phone (D139).
- Bold Text and Reduce Transparency: type comes from `tollType`'s system fonts, which iOS makes bolder; no content uses a material, and the tab bar's glass is Apple's. Both are checked on a device (`docs/device-protocol.md`).

## 5. The wordless test

The founders' measure of understandability (21 Nov 2026): **if every character on the screen were wiped, or the screen were in a language the user can't read, could they still understand what they're seeing?** Words should confirm what the screen already shows, not carry it alone.

A screen passes when, from its shapes, symbols, numbers, colour and position, someone can tell:

1. **Where am I?** Which screen, and which state it's in (blocked, waiting, paused, away, off).
2. **What's true now?** Is anything blocked, roughly until when, and what happens next.
3. **What do I do?** The one main action, and what's safe to ignore.
4. **Did it work?** After acting, the screen visibly changes to say so.

Two levels:
- **Wordless** (strict): every line is a bar, digits included. Render variant `wordless` (or `dark-wordless`) draws each `tollType` line as a placeholder bar. Judge with the normal render beside it.
- **Foreign** (lenient): letters unreadable, digits and symbols kept. Numbers, times and counts carry meaning here, which is why principle 4 holds.

How a screen earns it: one symbol per concept, used everywhere (a moon is Sleep, a pause symbol is a pause, a pin is a place); geometry for time and supply (the day's strip, the night picture, pips, bars); position that means the same thing on every screen (state at the top, the one action at the bottom); and colour only together with a shape or symbol (§4). This amends principle 4's "icons are rare" to "a symbol wherever it carries a concept". Decoration is still out.
