import Promises
import Words

struct FreeTimeWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  let whenDoYouWantIt = Phrase("When do you want free time?")
  let free = Phrase("Free")
  let starts = Phrase("Starts")
  let ends = Phrase("Ends")
  let startEarlier = Phrase("Start 5 minutes sooner")
  let startLater = Phrase("Start 5 minutes later")
  let endEarlier = Phrase("End 5 minutes sooner")
  let endLater = Phrase("End 5 minutes later")
  let addFreeTime = Phrase("Add free time.")
  let cannotRunPast = Phrase("Free time can’t run past the lock.")
  let chooseLockFirst = Phrase("Choose your lock times first.")
  let endFreeTime = Phrase("End free time")

  let wasItWellSpent = Phrase("Was last night’s free time well spent?")
  let yes = Phrase("Yes")
  let no = Phrase("No")
  let dontAsk = Phrase("Don’t ask again")
  let savedWell = Phrase("Saved as well spent.")
  let savedNotWell = Phrase("Saved as not well spent.")
  let turnBackOn = Phrase("You can turn it back on in Settings.")
  let inReview = Phrase("Your weekly review shows how much time was well spent.")
  var wontAsk: Phrase { Phrase("\(name) won’t ask this again.") }
  let changeAnswer = Phrase("Change my answer")
  func span(_ from: String, _ to: String) -> Phrase { Phrase("\(from) to \(to).") }

  func locks(_ time: String, minutesAfter minutes: Int) -> Phrase {
    Phrase(
      minutes == 0
        ? "Apps lock at \(time), when free time ends."
        : "Apps lock at \(time), \(minutes)\u{a0}minutes after free time ends.")
  }

  func stillLock(_ time: String) -> Phrase { Phrase("Apps still lock at \(time).") }
  func minutes(_ count: Int) -> Phrase { Phrase("\(count) minutes") }
  var cannotBlock: Phrase { Phrase("\(name) can’t block calls or messages.") }
  func until(_ time: String) -> Phrase { Phrase("Until \(time)") }

  var lines: [Line] {
    let headlines = [
      whenDoYouWantIt, addFreeTime, chooseLockFirst, wasItWellSpent, savedWell, savedNotWell,
      wontAsk,
    ]
    let text = [
      inReview, turnBackOn, cannotBlock, span("midnight", "midnight"),
      cannotRunPast, locks("midnight", minutesAfter: 0),
      locks("11:10\u{a0}pm", minutesAfter: 300), stillLock("midnight"),
    ]
    let buttons = [
      startEarlier, startLater, endEarlier, endLater, yes, no, dontAsk, changeAnswer,
      endFreeTime,
    ]
    let labels = [free, starts, ends, minutes(10), minutes(30), until("midnight")]
    return headlines.map { Line($0, .headline) } + text.map { Line($0, .text) }
      + buttons.map { Line($0, .button) } + labels.map { Line($0, .label) }
  }
}
