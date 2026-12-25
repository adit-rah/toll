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

  // The card.
  var hitASnag: Phrase { Phrase("\(name) hit a snag") }
  let notSaved = Phrase("Your last change isn’t saved yet. We’ll keep trying.")
  let lost = Phrase("Something you saved can’t be read any more.")
  var crashed: Phrase { Phrase("\(name) closed by itself more than once.") }
  let notNow = Phrase("Not now")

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
  let file = Phrase("File")
  let error = Phrase("Error")
  let place = Phrase("Where it stopped")
  let notSavedYet = Phrase("A change isn’t saved")
  let cantBeRead = Phrase("Something can’t be read")
  var closed: Phrase { Phrase("\(name) closed by itself") }

  func happened(_ what: Snag.What) -> Phrase {
    switch what {
    case .didntOpen: didntOpen
    case .cantRead: cantRead
    case .notSaved: notSavedYet
    case .lost: cantBeRead
    case .crashed: closed
    }
  }
  /// The card's one line, or nothing for what has a page of its own.
  func told(_ what: Snag.What) -> Phrase? {
    switch what {
    case .notSaved: notSaved
    case .lost: lost
    case .crashed: crashed
    case .didntOpen, .cantRead: nil
    }
  }
  func size(_ bytes: Int) -> Phrase { Phrase("\(max(0, bytes) / 1000) KB") }
  func times(_ count: Int) -> Phrase { Phrase(Format.count(max(1, count), "time")) }
  func day(_ date: Date, in calendar: Calendar) -> Phrase {
    Phrase(Format.monthDay(date, in: calendar))
  }

  var lines: [Line] {
    [didntOpen, cantRead, allWeGet, hitASnag].map { Line($0, .headline) }
      + [locked, unlocked, mayNotLock, notSaved, lost, crashed].map { Line($0, .text) }
      + [tryAgain, share, sendIt, dontSend, notNow].map { Line($0, .button) }
      + [
        whatHappened, howOften, lastTime, appVersion, iOSVersion, phone, happened(.didntOpen),
        happened(.cantRead), happened(.notSaved), happened(.lost), happened(.crashed), file, error,
        place, size(0), size(2000),
        times(1), times(12),
      ].map { Line($0, .label) }
  }
}
