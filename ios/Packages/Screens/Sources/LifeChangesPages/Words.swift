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

  var stayQuiet: Phrase { "\(name) will stay quiet for now.".line }
  var nothingAsked: Phrase {
    "No questions, tests or sleep times until you turn them back on.".line
  }

  var stopAsking: Phrase { "Should \(name) stop asking questions?".line }
  var remindersStop: Phrase {
    "Your apps still lock at night. Reminders and questions stop.".line
  }
  var yesStop: Phrase { "Yes, stop them".line }
  var noKeep: Phrase { "No, keep them".line }

  func baby(since: String) -> Phrase { "You have a new baby, since \(since).".line }
  func hard(since: String) -> Phrase { "A hard time, since \(since).".line }
  func shifts(since: String) -> Phrase { "You work shifts, since \(since).".line }
  func ramadan(since: String) -> Phrase { "It’s Ramadan, since \(since).".line }
  var quietStillLocks: Phrase { "\(name) is quiet. Your apps still lock at night.".line }
  var stillLock: Phrase { "Your apps still lock.".line }
  var backToNormal: Phrase { "Go back to normal".line }

  var pickUp: Phrase { "Pick up where you left off?".line }
  func stillHere(month: String, lock: String) -> Phrase {
    "Your plan from \(month) is still here. Apps would lock at \(lock).".line
  }
  var startTonight: Phrase { "Yes, start tonight".line }
  var startFresh: Phrase { "Start fresh".line }

  public var lines: [Line] {
    let longest = "September 30"
    return [
      .init(stayQuiet, .headline), .init(nothingAsked, .text), .init(shared.ok, .button),
      .init(stopAsking, .headline), .init(remindersStop, .text), .init(yesStop, .button),
      .init(noKeep, .button), .init(shared.callOrTextForHelp, .button),
      .init(baby(since: longest), .headline), .init(hard(since: longest), .headline),
      .init(shifts(since: longest), .headline), .init(ramadan(since: longest), .headline),
      .init(quietStillLocks, .text), .init(stillLock, .text), .init(backToNormal, .button),
      .init(pickUp, .headline),
      .init(stillHere(month: "September", lock: "12:55 am"), .text),
      .init(startTonight, .button), .init(startFresh, .button),
    ]
  }
}

extension String {
  fileprivate var line: Phrase { Phrase(self) }
}
