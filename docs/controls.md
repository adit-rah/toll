# How each control behaves

This page decides what a control does under a finger. Sizes, colors and the movements between pages are in `Look` and `Stage`. If the app and this page disagree, fix whichever is wrong in the same change. Every control lives in `Stage`, once. A screen never gives one a behavior, a time or a look of its own.

## The rules, for every control

1. **It answers in the next frame.** The finger comes down, the control looks pressed. The finger lifts, the control shows what was asked for. Neither waits for saving, for the lock, for iPhone or for a page.
2. **A page is never drawn half way.** Until a tap has been carried out, the page is the one that was touched, with that control turned. Then it's the new one, whole. No row, time or word may show a state in between. This is for what the phone answers itself. Where a server or the App Store answers, the button says it's at work and the page goes on (`isElsewhere` in `StageRules/Walk.swift`).
3. **What comes, goes or moves on a page that stays is seen to do so,** all of it in one movement. Nothing pops, but for the words of a sentence: they change at once where they stand, and only a time or a number fades into the next. What didn't change doesn't move. The words of two pages are never seen over each other: old out, new in, same total.
4. **No tap is thrown away in silence.** A tap counts for the control it came down on. The only ones not heard: the second half of a double tap that has just turned the page, and a tap on a control that slid under the finger as it came down. A second tap on something that may happen only once shows that the first is still at work.
5. **Turning something on, off and on again ends on.** The last tap wins, however fast they come.
6. **If it's refused, it goes back,** in the same movement, and the page says why.
7. **Nothing to wait for.** A movement never holds up the next tap.
8. **What moves together is one piece.** A knob holds its tick, a row holds its time, name, reason and switch. A part of a control is never put in or taken out when it's turned: it's always there, and fades or moves with the rest.
9. **iPhone's own first, and the simplest that does it.** We draw a control ourselves only when iPhone's can't look or behave as this page asks.

## Times

| What | How long |
| --- | --- |
| Pressed look comes | the next frame, also for a quick tap in a list that scrolls |
| Pressed look goes | 0.15 s, fading |
| A switch's knob, a tick, a chosen line | 0.2 s, no bounce |
| Rows and blocks coming, going or moving | 0.25 s. What comes fades in where it will stay, what goes fades out, the rest slides once that's gone. Where nothing slides, the rest is there at once, but no sooner |
| Working sign | after 0.15 s, on the control itself, without moving its words |
| Double tap on a page that has just turned | not heard within 0.3 s and 30 points of the tap that turned it |

With Reduce Motion everything that would move fades, in the same time, and a page goes as one, its view with its words, before the next one comes. With Low Power Mode everything fades too. After the lock nothing slides.

While apps lock, unlock or are undone, the sky, the land, the ground and the bar of tabs turn to the next hour by one progress. Words on the sky are never shown in a color that can't be read on it at that moment: they come when it can.

## Each control

| Control | Pressed | Chosen or on | Also |
| --- | --- | --- | --- |
| Main button, quiet button | The block dims | | Working sign at its left. Unavailable: faded, not pressable, and the page says what's missing |
| Words button, link | Words dim | | At least 44 by 44 |
| Row that opens | Whole row dims | | The arrow belongs to it |
| Row with a switch | Knob and row dim | Track fills and the knob slides across with its tick | The whole row is the switch |
| Row to tick, where several may be chosen | Whole row dims | The box fills, the tick appears in it and the name is heavier, all at once | The box and its tick are one piece |
| Answer, one of several | The whole block dims | The line around it fades off the old one and onto the new, both at once. No size changes, so nothing under it moves | If choosing also turns the page, the line is seen first in the same frame. A block has no arrow and no tick: it does what it says at once |
| Segments, shapes, colors, windows | The piece dims | The mark fades off the old one and onto the new, and the heavier words with it. It crosses no words | |
| Stepper, minus and plus | The button dims | The number and its am or pm are one piece. It changes in place, digits as wide as each other. It fades from one to the next after a tap. While it's held nothing on the page fades, and at the limit what moves still moves | Held, it steps after 0.5 s, then ten times a second, and faster after 1.5 s. Each step is felt, and the lift adds none. At its limit it stops, the sign fades and says why. Nothing under it moves because of its own tap: a note about the time keeps the room its longest time needs. The word at the limit stands beside the name, where it takes no room. Only the largest text says it below the signs, in a whole sentence |
| Wheel | iPhone's own | iPhone's own | The page follows it once it rests |
| Field | | Where writing is all a page is for, the keyboard comes by itself once the page is on show, so the page never waits for it. Elsewhere it comes with a tap on the field | Typing is never dropped or put in another order |
| Drag to put in order | The row lifts as a block and follows the finger | Others make room as it passes | Let go, it settles from where the finger left it, and the others stay |
| Tonight's clear sky, held | | | Windows opens at half a second, the finger still down |
| Way out | Dims | | Always heard |
| Tab | The sign and its word dim | The one block slides to it, and the picture and the word light up with it | The bar is solid, so nothing shows through its words. Touch and hold shows a tab large. The tabs leave with the page they belong to |

## Felt

| What | Felt |
| --- | --- |
| A switch, tick, choice, segment or step that changed | iPhone's light "selection" tap |
| Tonight's sky, held until Windows opened | The same |
| Refused | iPhone's "warning" tap |
| Buttons, rows, page turns | nothing |
| After the lock, and on "I can't sleep" | nothing, whatever it is |

## Said

VoiceOver hears the new value of the control it's on, once, after it changed. A change elsewhere on the page is said only if it answers the tap.

## Adding one

1. iPhone's own first (rule 9). Ours is a case of `Part` and one view in `Stage`, reached from `PartView`.
2. It draws the value the page gives it and sends a tap with `context.send`. It keeps no value of its own and starts no movement: the stage does both.
3. Say how a tap turns it in `Part.turned` (`StageRules/Between.swift`), and in `Controls` what can be tapped: the compiler asks. Test both there.
4. `Pressed()` is the only pressed look. What says that it's chosen is `Tick`, `ringed(_:_:corner:)` or `shows(_:)`, always there (rule 8).
5. What acts at once is a block (`blockFill`), what stands in a list is a row with a line (`lineOver`). Only a picture to choose from has an outline.
6. The gap from one line of words to the next is `under(_:by:)`, from letter to letter. A part puts no room over or under itself: `Part.empty` says what its own lines leave there, and the page does the rest.
7. Other gaps and corners come from `Metrics.Space` and `Metrics.Corner`, colors and type from the rest of `Look`, times from `StageNumbers`. `check-walls.py` refuses a gap or a corner written as a number. A size that one piece alone uses is a named value in that piece.

## Done means

A control is done when all of this has been seen, on the newest iPhone and the smallest one:

- pressed, turned, turned back, tapped twice fast, tapped right as its page arrives, and refused, each filmed and looked at one frame at a time;
- the page between the touch and the answer is the one rule 2 asks for, held by a test;
- at the largest text, with Reduce Motion and with VoiceOver;
- touch to change within 2 frames on the Mac's simulator, 50 taps in a row, with the page as full as it gets.
