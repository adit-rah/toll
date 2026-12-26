import Promises
import Words

struct SwitchWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  let on = Phrase("On")
  let off = Phrase("Off")
  let inTheMorning = Phrase("You can change this when your apps unlock.")

  // MARK: Notifications and questions
  let notifications = Phrase("Notifications and questions")
  func name(of which: MessageSwitch) -> Phrase {
    switch which {
    case .reminderBeforeLock: Phrase("Reminder before the lock")
    case .weeklyReview: Phrase("Weekly review")
    case .questionsAboutYourTime: Phrase("Questions about your time")
    case .suggestedTimes: Phrase("Suggested times")
    case .cards: Phrase("Cards")
    case .planLines: Phrase("Lines from your plan")
    case .friendNotes: Phrase("Notes from friends")
    case .friendGoToBed: Phrase("Friends can tell you to go to bed")
    case .askAboutTheApp: "Can we ask you about \(name)?".phrase
    }
  }
  func detail(of which: MessageSwitch) -> Phrase? {
    switch which {
    case .reminderBeforeLock: nil
    case .weeklyReview: Phrase("Sundays")
    case .questionsAboutYourTime: Phrase("Up to 3 a week")
    case .suggestedTimes: Phrase("When your sleep changes")
    case .cards: Phrase("One a day on your home screen")
    case .planLines: Phrase("Such as when to dim the lights")
    case .friendNotes: Phrase("No sound after your apps lock")
    case .friendGoToBed: Phrase("Only friends you allow")
    case .askAboutTheApp: Phrase("One question, once")
    }
  }
  var atMost: Phrase {
    ("From \(name), at most one a day and one a night. Friends can add "
      + "\(Numbers.friendNotesAnEvening) in an evening.").phrase
  }
  let askFreeTime = Phrase("Ask if free time was well spent")
  let faultsAlways = Phrase("If a lock fails, you always hear about it.")
  let wontHear = Phrase("Notifications are off. You won’t hear if a lock fails.")

  // MARK: Edit home screen
  let editHome = Phrase("Edit home screen")
  let showOrHide = Phrase("Show, hide or reorder. Your locks keep working either way.")
  let tonightsTimes = Phrase("Tonight’s times")
  let alwaysShown = Phrase("Always shown")
  func name(of part: HomeOrder.Part, daytime: String?) -> Phrase {
    switch part {
    case .lastNight: Phrase("Last night")
    case .thisWeek: Phrase("This week")
    case .test: Phrase("10-day test")
    case .tasks: SharedWords().tomorrowsTasks
    case .daytimeLock: "\(daytime ?? "Daytime") lock".phrase
    }
  }
  let needsHealth = Phrase("Needs Apple Health")
  let whileATestRuns = Phrase("Shown while a test is running")
  func weekdays(_ hours: String) -> String { "Weekdays, \(hours)" }

  var lines: [Line] {
    let labels: [Phrase] =
      [
        on, off, askFreeTime, tonightsTimes, alwaysShown, needsHealth, whileATestRuns,
        weekdays("9:00\u{a0}am to 5:00\u{a0}pm").phrase,
      ] + MessageSwitch.allCases.map(name) + MessageSwitch.allCases.compactMap(detail)
      + HomeOrder.Part.allCases.map { name(of: $0, daytime: "Study") }
    return [notifications, editHome].map { Line($0, .headline) }
      + [inTheMorning, atMost, faultsAlways, wontHear, showOrHide].map { Line($0, .text) }
      + labels.map { Line($0, .label) }
  }
}
