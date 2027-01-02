# The Mac and pictures

How to ask: [`../local-mac.md`](../local-mac.md). Scenarios, sizes and films: [`../renders.md`](../renders.md).

- **A still picture doesn't show timing,** a pop or a jump. Film it (a `motion` line) and look frame by frame (`ios/scripts/motion-strip.sh`).
- **A film of one frame means nothing changed:** a lost tap, often the first of a run, or a dead button. Check `steps.txt` and film it again.
- **A picture is right and the app is wrong, because a render stands still at a made-up moment** and the app's window keeps time by the phone (`runs` in `RunningApp/PageWindows.swift`). What depends on the hour is looked at in the running app too.
- **A page looks empty or broken because it was opened without its data.** Give the scenario the person, hour or state the page needs before reporting it.
- **A run of pictures ends well with every one blank.** Look at two before starting the rest, and at the folder before counting them.
- **A standstill is put down to the wrong page,** because its time was matched to the nearest tap. Match it to the page that had come, and take stacks before naming a cause.
- **The first screenful at standard size looks fine.** Look at the smallest iPhone, the largest text and dark, and scroll.
- **Two machines' pictures differ by themselves.** Compare before and after from the same one.
- **SwiftUI and iPhone's frameworks don't compile on Linux.** A new case in an `enum` of `Promises` that pages use breaks each `switch` over it in `Stage/Sources/Stage` and `Next`: look, then wait for the compile.
- **A test on the Mac passes and Linux fails, or the other way round.** The gate decides. The Mac stops a package's tests at 7 minutes, so filter a big one, and a filter that matches nothing counts as failed.
- **A gap is right at one text size and wrong at another.** It was given in points round a box. Give it from letter to letter (`Gap`), and look at the largest text too.
- **Widget words come out at half their size on iOS 26 and right on iOS 27:** `minimumScaleFactor` without a fixed height. Look at widget pictures from GitHub's Mac too.
- **A page differs from its drawing and the app is right:** the made-up moment is another one (no last night, the wrong step, a lock already there). Look at what the scenario sets before you change the app.
- **A film is missing, or shows another scenario's steps.** A film's folder has only the beginning of its line, so of two lines that begin alike the last one stays. Give one another minute (`new-page-lock-now+2246`).
- **Something moves and nobody sees it.** Frames were drawn, but each looked like the one before: many small things alike, evenly apart, on one way. Film it and compare frames a second apart; give each its own size, pace and turn.
