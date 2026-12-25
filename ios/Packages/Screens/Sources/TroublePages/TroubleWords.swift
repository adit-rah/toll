import Foundation
import Promises
import Words

struct TroubleWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  // The bare page.
  var didntOpen: Phrase { Phrase("\(name) didn’t open properly") }
  var cantRead: Phrase { Phrase("\(name) can’t open your plan yet") }
  let locked = Phrase("Your apps are locked.")
  let unlocked = Phrase("Your apps are unlocked.")
  let mayNotLock = Phrase("They may not lock again tonight.")
  let tryAgain = Phrase("Try again")
  let share = Phrase("Share what happened")

  // What gets sent.
  let allWeGet = Phrase("This is all we’ll get.")
  let sendIt = Phrase("Send it")
  let dontSend = Phrase("Don’t send it")
  let whatHappened = Phrase("What happened")
  let howOften = Phrase("How often")
  let lastTime = Phrase("Last time")
  let appVersion = Phrase("App version")
  let iOSVersion = Phrase("iOS version")
  let phone = Phrase("Kind of iPhone")

  func happened(_ what: Snag.What) -> Phrase {
    switch what {
    case .didntOpen: didntOpen
    // Nothing tells of the last three yet, and they have no words of their own.
    case .cantRead, .notSaved, .lost, .crashed: cantRead
    }
  }
  func times(_ count: Int) -> Phrase { Phrase(Format.count(max(1, count), "time")) }
  func day(_ date: Date, in calendar: Calendar) -> Phrase {
    Phrase(Format.monthDay(date, in: calendar))
  }

  var lines: [Line] {
    [didntOpen, cantRead, allWeGet].map { Line($0, .headline) }
      + [locked, unlocked, mayNotLock].map { Line($0, .text) }
      + [tryAgain, share, sendIt, dontSend].map { Line($0, .button) }
      + [
        whatHappened, howOften, lastTime, appVersion, iOSVersion, phone, happened(.didntOpen),
        happened(.cantRead),
        times(1), times(12),
      ].map { Line($0, .label) }
  }
}
