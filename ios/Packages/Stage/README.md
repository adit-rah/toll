# Stage

One stage draws every page. A page is data: a feature says what's on it and what each tap asks for, and the stage does the layout, the type, the colors, the movement and the night. A page never names a color, a size or an animation.

## A page in 20 lines

```swift
public enum AlarmPages: Feature {
  public static let pages = [PageID("alarm")]
  public static func start(_ page: PageID, _ now: Snapshot) -> Bool { false }

  public static func page(_ id: PageID, _ isSet: Bool, _ now: Snapshot) -> Page {
    let words = AlarmWords()
    return Page(
      id, .above, wayOut: .close, title: words.title, lead: words.lead,
      parts: [.timePicker(id: "wake", name: words.wake, value: TimeOfDay(7))],
      main: PageButton("save", words.save, .main, enabled: !isSet),
      others: [PageButton("none", words.noAlarm, .outline)])
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ isSet: inout Bool, _ now: Snapshot
  ) -> [PageStep] {
    if input == .tap("save") { isSet = true }
    return input == .tap("none") ? [.close] : []
  }
}
```

The words come from a words file, never from the page. The button's `id` is what comes back in a `PageInput`.

## What to reach for

- `layout`: `.list` for lists and forms, `.above` for a question under the picture, `.whole` for a moment, `.home` for Tonight.
- `main` is the one filled button. `others` are at most two outlines or words. `beside` puts two on one line.
- `wayOut`: `.back`, `.close`, or `.anywhere(words)`.
- `finePrint` is the small line under the buttons. `Phrase(..., large:)` gives fewer words for the largest text. `corner` is one small button by the title.
- `everySecond` redraws a page whose words count down.

## What the stage does by itself

After the lock it dims, holds still, makes buttons bigger, moves what can be tapped within reach and fades to black when left alone. Some parts don't belong there, and the check over every feature's pages (`Proof`) says which.

To put a feature on the stage, add it to the app's list of pages. `StageRules` builds and is tested on Linux. `Stage` only draws.
