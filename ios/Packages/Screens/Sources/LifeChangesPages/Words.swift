import Promises
import Words

/// What the pages about a change in someone's life say. Pictures' words are letter for letter.
public struct LifeChangeWords: WordBook {
  public let name: AppName
  let shared: SharedWords

  public init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  public init() { self.init(name: .current) }

  var stayQuiet: Phrase { "\(name) can stay quiet for now.".line }
  var stayQuietButton: Phrase { "Stay quiet".line }
  var nothingAsked: Phrase {
    "No questions, tests or sleep times until you turn them back on.".line
  }

  var stopAsking: Phrase { "Should \(name) stop asking questions?".line }
  var remindersStop: Phrase {
    "Your apps still lock at night. Reminders and questions stop.".line
  }
  var yesStop: Phrase { "Yes, stop them".line }
  var noKeep: Phrase { "No, keep them".line }

  func baby(since day: String?) -> Phrase { "You have a new baby\(from(day)).".line }
  func hard(since day: String?) -> Phrase { "A hard time\(from(day)).".line }
  func shifts(since day: String?) -> Phrase { "You work shifts\(from(day)).".line }
  func ramadan(since day: String?) -> Phrase { "It’s Ramadan\(from(day)).".line }
  private func from(_ day: String?) -> String { day.map { ", since \($0)" } ?? "" }
  var quietStillLocks: Phrase { "\(name) is quiet. Your apps still lock at night.".line }
  var imIll: Phrase { "I’m ill".line }
  var stillTrue: Phrase { "Is this still true?".line }
  var stillLock: Phrase { "Your apps still lock.".line }
  var backToNormal: Phrase { "Go back to normal".line }

  var pickUp: Phrase { "Pick up where you left off?".line }
  func stillHere(month: String, lock: String) -> Phrase {
    "Your plan from \(month) is still here. Apps would lock at \(lock).".line
  }
  var startTonight: Phrase { "Yes, start tonight".line }
  var startFresh: Phrase { "Start fresh".line }

  var ramadanTitle: Phrase { "Ramadan".line }
  var ramadanLead: Phrase { "Up before dawn, then back to sleep. Set your own times.".line }
  var firstDay: Phrase { "First day".line }
  var firstDayMayDiffer: Phrase {
    "The first day can differ by a day where you are. Change it if yours does.".line
  }
  var locksAgain: Phrase {
    "Apps lock again while you go back to sleep. \(name) leaves out coffee, and asks nothing about your nights."
      .line
  }
  var apps: Phrase { "Apps".line }
  func andMore(_ count: Int) -> Phrase { "and \(count) more".line }
  func name(of field: RamadanTimes.Field) -> Phrase {
    switch field {
    case .suhoor: "Up for suhoor".line
    case .backToSleep: "Back to sleep".line
    case .up: "Up for the day".line
    case .lock: "Apps lock".line
    }
  }

  var shiftsTitle: Phrase { "When do you work?".line }
  var shiftsLead: Phrase { "Apps lock 30 minutes before you sleep each day.".line }
  var tapDays: Phrase { "Tap the days you work.".line }
  var sleepTitle: Phrase { "When do you sleep?".line }
  var saveShifts: Phrase { "Save my shifts".line }
  var askEachDay: Phrase { "Ask me each day".line }
  func name(of kind: Shifts.Kind) -> Phrase {
    switch kind {
    case .day: "Day shift".line
    case .night: "Night shift".line
    case .off: "Off".line
    }
  }
  func name(of end: ShiftTimes.End) -> Phrase {
    switch end {
    case .asleep: "Asleep".line
    case .awake: "Awake".line
    }
  }

  public var lines: [Line] {
    let longest = "September 30"
    return [
      .init(stayQuiet, .headline), .init(nothingAsked, .text), .init(stayQuietButton, .button),
      .init(stopAsking, .headline), .init(remindersStop, .text), .init(yesStop, .button),
      .init(noKeep, .button), .init(shared.callOrTextForHelp, .button),
      .init(baby(since: longest), .headline), .init(hard(since: longest), .headline),
      .init(shifts(since: longest), .headline), .init(ramadan(since: longest), .headline),
      .init(quietStillLocks, .text), .init(stillLock, .text), .init(backToNormal, .button),
      .init(imIll, .label), .init(stillTrue, .headline), .init(shared.yes, .button),
      .init(shared.no, .button),
      .init(pickUp, .headline),
      .init(stillHere(month: "September", lock: "12:55 am"), .text),
      .init(startTonight, .button), .init(startFresh, .button),
      .init(ramadanTitle, .headline), .init(ramadanLead, .text), .init(firstDay, .label),
      .init(firstDayMayDiffer, .text), .init(locksAgain, .text), .init(shared.save, .button),
      .init(shared.done, .button), .init(apps, .label), .init(andMore(99), .text),
      .init(shared.chooseApps, .button), .init(shared.changeTheTimes, .button),
      .init(shiftsTitle, .headline), .init(shiftsLead, .text), .init(tapDays, .text),
      .init(shared.next, .button), .init(sleepTitle, .headline),
      .init(saveShifts, .button), .init(askEachDay, .button),
    ] + RamadanTimes.Field.allCases.map { .init(name(of: $0), .label) }
      + Shifts.Kind.allCases.map { .init(name(of: $0), .label) }
      + ShiftTimes.End.allCases.map { .init(name(of: $0), .label) }
  }
}

extension String {
  fileprivate var line: Phrase { Phrase(self) }
}
