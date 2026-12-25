# Voice

Says the words for "Play something to listen to". Which word comes next, how long between and when it
stops are `Listening`, in `Screens/Sources/CantSleepPages/Voice`.

The app keeps one `Speaker`, from `PhoneVoice.speaker`:

- Hand it each `OwnCommand`; it takes those for the voice. Call `write(into:)` when it says it changed.
- Keep `voice.topic` between launches and pass it in.
- `alarm` gives the alarm that's next, or ringing. It's quiet before then.
- The app's `Info.plist` needs `UIBackgroundModes` with `audio`, or it goes quiet when the screen locks.

Interrupted for less than a minute, it goes on by itself if iPhone says it may. Interrupted for longer,
it stays quiet, and "Play" goes on with what's left of its 10 minutes. Once stopped, by "Stop", the
headphones or the end of the 10 minutes, it starts again only from "Play".
