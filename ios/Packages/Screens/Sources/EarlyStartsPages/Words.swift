import Promises
import Words

/// What the pages about early starts and late events say. Pictures' words are letter for letter.
public struct EarlyStartWords: WordBook {
  public let name: AppName
  let shared: SharedWords

  public init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  public init() { self.init(name: .current) }

  var watch: Phrase { "Watch for early starts and late events?".phrase }
  var wholeCalendar: Phrase {
    "iPhone will ask for your whole calendar. \(name) keeps only start and end times.".phrase
  }
  var useCalendar: Phrase { "Use my calendar".phrase }

  var whichDays: Phrase { "Which days do you start early?".phrase }
  /// By the morning's weekday, 1 is Sunday.
  var mornings: [(Int, Phrase)] {
    [
      (2, "Monday".phrase), (3, "Tuesday".phrase), (4, "Wednesday".phrase),
      (5, "Thursday".phrase), (6, "Friday".phrase),
    ]
  }
  var setThoseTimes: Phrase { "Set those times".phrase }
  var changesWeekly: Phrase { "It changes every week".phrase }
  var appsLock: Phrase { "Apps lock".phrase }
  var appsUnlock: Phrase { "Apps unlock".phrase }

  public var lines: [Line] {
    [
      .init(watch, .headline), .init(wholeCalendar, .text), .init(useCalendar, .button),
      .init(shared.noThanks, .button), .init(whichDays, .headline),
      .init(setThoseTimes, .button), .init(changesWeekly, .button), .init(appsLock, .label),
      .init(appsUnlock, .label),
    ] + mornings.map { .init($0.1, .label) }
  }
}

extension String {
  fileprivate var phrase: Phrase { Phrase(self) }
}
