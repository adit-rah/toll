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

  /// `reminders`: whether the app may use Reminders, or nil if it never asked. Without that it can't
  /// take away the ones it made.
  func goes(_ what: Goes, reminders: Bool?) -> Phrase {
    switch what {
    case .locks: Phrase("Your locks, chosen apps and places. Any locked apps unlock first.")
    case .plan: Phrase("Your plan, your answers, your sleep times and your nights.")
    case .tasks:
      reminders == true
        ? Phrase("Tomorrow’s tasks, and the reminders made for them.") : Phrase("Tomorrow’s tasks.")
    case .messages: Phrase("Alarms, notifications, and what you answered.")
    case .friends: Phrase("Friends, their notes, and your box on our server.")
    case .windows: Phrase("Your settings, the window you chose and your count of nights.")
    case .earlier: "Anything an older version of \(name) left on this iPhone.".phrase
    }
  }

  func stays(_ what: Stays, reminders: Bool?) -> Phrase {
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
      switch reminders {
      // The reminder of a task whose day is over is no longer the app's to find.
      case true?:
        Phrase(
          "What’s in Apple Health, and anything else in Reminders. A task from an earlier day may "
            + "still be there. You can delete that in those apps.")
      case false?:
        ("What’s in Apple Health, and any reminders made for your tasks, because Reminders is off "
          + "for \(name). You can delete that in those apps.").phrase
      case nil: Phrase("What’s in Apple Health and Reminders. You can delete that in those apps.")
      }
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
  let nothingDeleted = Phrase("Nothing was deleted.")
  let makeRoom = Phrase("This iPhone is full. Make some room, then try again.")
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
  var noOtherPhone: Phrase {
    ("To delete Friends too, delete everything on that iPhone. If you don’t, its box on our server "
      + "closes by itself after \(Format.count(Numbers.boxDays, "day")) without a visit.").phrase
  }
  var couldntCheck: Phrase {
    ("iCloud couldn’t say if Friends is still on. If it is, its box on our server closes by "
      + "itself after \(Format.count(Numbers.boxDays, "day")) without a visit.").phrase
  }

  var lines: [Line] {
    [working, done, notAll, nothingDeleted].map { Line($0, .headline) }
      // As drawn. With a much longer name it would no longer fit a headline.
      + [question].map { Line($0, .text) }
      + ([
        cantUndo, makeRoom, appsFirst, asNew, triesAgain, boxWaits, beforeSetup, friendsElsewhere,
        noOtherPhone, couldntCheck,
      ]
      + [true, false, nil].flatMap { reminders in
        Goes.allCases.map { goes($0, reminders: reminders) }
          + Stays.allCases.map { stays($0, reminders: reminders) }
      }).map { Line($0, .text) }
      + [delete, setUpAgain, tryAgain].map { Line($0, .button) }
      + ([whatGoes, whatStays, whatsLeft] + Deleting.Step.allCases.map(left)).map {
        Line($0, .label)
      }
  }
}
