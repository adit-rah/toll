import Foundation
import Promises
import Words

struct TellUsWords: WordBook {
  let name: AppName
  let shared: SharedWords

  init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  init() { self.init(name: .current) }

  // Writing to us.
  let whatToTell = Phrase("What do you want to tell us?")
  let readItFirst = Phrase("You’ll read all of it before you send it.")
  let writeHere = Phrase("Write it here")

  // After setup.
  var inAWeek: Phrase { Phrase("Can we ask you about \(name) in a week?") }
  let threeQuestions = Phrase("Three short questions, then you choose what we get.")
  let askMe = Phrase("Yes, ask me")

  // A week later.
  var stillLocking: Phrase { Phrase("Is \(name) still locking your apps at night?") }
  let sometimes = Phrase("Sometimes")
  let oneChange = Phrase("What’s one thing you’d change?")
  let mayWeTalk = Phrase("Can we talk to you about it?")
  let byEmail = Phrase("We’d write to you by email.")
  let nothingToAsk = Phrase("Nothing to ask right now")

  // What gets sent.
  let allWeGet = Phrase("This is all we’ll get.")
  let subject = Phrase("Subject")
  var aboutTheApp: Phrase { Phrase("About \(name)") }
  let whatYouWrote = Phrase("What you wrote")
  let appVersion = Phrase("App version")
  let iOSVersion = Phrase("iOS version")
  let andYourAddress = Phrase("And your email address. You can still change the email.")
  let whereYouSend = Phrase("It goes only where you send it.")
  let whoReads = Phrase("Two people read it. We delete it after 90\u{a0}days, or when you ask.")
  let sendIt = Phrase("Send it")
  let dontSend = Phrase("Don’t send it")

  func says(_ answer: TellUs.Locking) -> Phrase {
    switch answer {
    case .yes: shared.yes
    case .sometimes: sometimes
    case .no: shared.no
    }
  }
  func says(_ yes: Bool) -> Phrase { yes ? shared.yes : shared.no }

  var lines: [Line] {
    [
      whatToTell, inAWeek, stillLocking, oneChange, mayWeTalk, nothingToAsk, allWeGet,
    ].map { Line($0, .headline) }
      + [readItFirst, threeQuestions, byEmail, andYourAddress, whereYouSend, whoReads].map {
        Line($0, .text)
      }
      + [askMe, sendIt, dontSend].map { Line($0, .button) }
      + [writeHere, sometimes, subject, aboutTheApp, whatYouWrote, appVersion, iOSVersion].map {
        Line($0, .label)
      }
  }
}
