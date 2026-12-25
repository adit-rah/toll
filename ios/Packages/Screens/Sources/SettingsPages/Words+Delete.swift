import Promises
import Words

struct DeleteWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  var question: Phrase { "Delete everything \(name) has worked out?".phrase }
  let cantUndo = Phrase("You can’t undo this.")
  let delete = Phrase("Delete")
  let whatGoes = Phrase("What goes")
  let whatStays = Phrase("What stays")

  func goes(_ what: Goes) -> Phrase {
    switch what {
    case .locks: Phrase("Your locks, chosen apps and places. Any locked apps unlock first.")
    case .plan: Phrase("Your plan, your answers, your sleep times and your nights.")
    case .messages: Phrase("Alarms, notifications, and what you answered.")
    case .friends: Phrase("Friends, their notes, and your box on our server.")
    case .windows: Phrase("Your settings, and the window you chose.")
    case .earlier: "Anything an earlier version of \(name) left on this iPhone.".phrase
    }
  }

  func stays(_ what: Stays) -> Phrase {
    switch what {
    case .gifts:
      Phrase(
        "Windows you were given. They’re yours, and Apple can’t give them back. "
          + "The receipt in iCloud doesn’t say who gave them.")
    case .otherPhone:
      Phrase("Friends, if another iPhone of yours has it. Delete it there.")
    case .purchases:
      Phrase("Windows you bought. Apple keeps those, and “Restore purchase” brings them back.")
    case .otherApps:
      Phrase("What’s in Apple Health and Reminders. You can delete that in those apps.")
    }
  }

  // MARK: How it went
  let working = Phrase("Deleting everything")
  let appsFirst = Phrase("Your apps unlock first. You can close this page.")
  let done = Phrase("Everything here is deleted.")
  var asNew: Phrase { "\(name) is as it was on the first day.".phrase }
  let setUpAgain = Phrase("Set up again")
  let tryAgain = Phrase("Try again")
  let notAll = Phrase("Not everything is deleted yet.")
  let whatsLeft = Phrase("Still to go")
  var triesAgain: Phrase { "\(name) tries again each time you open it.".phrase }
  var boxWaits: Phrase {
    "This needs the internet. \(name) tries again each time you open it.".phrase
  }
  let beforeSetup = Phrase("You can set up again when these are gone.")

  func left(_ step: Deleting.Step) -> Phrase {
    switch step {
    case .locks: Phrase("Your locks")
    case .box: Phrase("Your box for friends’ notes, on our server")
    case .alarms: Phrase("Alarms")
    case .notifications: Phrase("Notifications")
    case .places: Phrase("Places")
    case .tasks: Phrase("Checks in the background")
    case .files: Phrase("Files on this iPhone")
    case .choices: Phrase("Settings")
    case .keychain: Phrase("What’s in this iPhone’s Keychain")
    case .widgets: Phrase("What the widget shows")
    }
  }

  let friendsElsewhere = Phrase("Friends is on another iPhone of yours, and stays there.")
  let noOtherPhone = Phrase(
    "To delete Friends too, delete everything on that iPhone. "
      + "If you no longer have it, you can close Friends from here.")
  let closeFromHere = Phrase("Close Friends from here")
  let closeQuestion = Phrase("Close Friends on your other iPhone?")
  let closeStops = Phrase("Friends stops working on that iPhone, and notes no longer reach you.")
  let closeForgets = Phrase("Your box on our server is erased, with any notes in it.")
  let closeIt = Phrase("Close Friends")
  var couldntCheck: Phrase {
    ("iCloud couldn’t say if Friends is still on. If it is, its box on our server closes by "
      + "itself after \(Format.count(Numbers.boxDays, "day")) without a visit.").phrase
  }

  var lines: [Line] {
    [working, done, notAll, closeQuestion].map { Line($0, .headline) }
      // As drawn. With a much longer name it would no longer fit a headline.
      + [question].map { Line($0, .text) }
      + ([
        cantUndo, appsFirst, asNew, triesAgain, boxWaits, beforeSetup, friendsElsewhere,
        noOtherPhone, closeStops, closeForgets, couldntCheck,
      ] + Goes.allCases.map(goes) + Stays.allCases.map(stays)).map { Line($0, .text) }
      + [delete, setUpAgain, tryAgain, closeFromHere, closeIt].map { Line($0, .button) }
      + ([whatGoes, whatStays, whatsLeft] + Deleting.Step.allCases.map(left)).map {
        Line($0, .label)
      }
  }
}
