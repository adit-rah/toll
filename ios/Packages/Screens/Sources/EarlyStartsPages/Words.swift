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

  var whatsComing: Phrase { "What’s coming up?".phrase }
  var planStays: Phrase { "Your plan stays the same until then.".phrase }
  var kinds: [(String, Phrase)] {
    [
      ("exam", "An exam or a deadline".phrase), ("race", "A race or a game".phrase),
      ("flight", "A flight".phrase), ("first", "A first day".phrase),
      ("other", "Something else".phrase),
    ]
  }
  var untilThen: Phrase { "Until then".phrase }
  var usualPlanOnly: Phrase { "Your usual plan. No tests, suggestions or questions.".phrase }
  func night(of day: String) -> Phrase { "\(day) night".phrase }
  func morning(of day: String) -> Phrase { "\(day) morning".phrase }
  var halfHourEarlier: Phrase { "30 minutes earlier than usual".phrase }
  func appsLockCount(_ count: Int) -> Phrase {
    "\(Format.apps(count)) \(count == 1 ? "locks" : "lock")".phrase
  }
  var usualTime: Phrase { "Your usual time".phrase }
  var alarm: Phrase { "Alarm".phrase }
  var secondAlarm: Phrase { "Second alarm".phrase }
  var toBeSafe: Phrase { "To be safe".phrase }
  var changeTheDay: Phrase { "Change the day".phrase }
  var backToNormal: Phrase { "Go back to normal".phrase }

  public var lines: [Line] {
    [
      .init(watch, .headline), .init(wholeCalendar, .text), .init(useCalendar, .button),
      .init(shared.noThanks, .button), .init(whichDays, .headline),
      .init(setThoseTimes, .button), .init(changesWeekly, .button), .init(appsLock, .label),
      .init(appsUnlock, .label), .init(whatsComing, .headline), .init(planStays, .text),
      .init(untilThen, .label), .init(usualPlanOnly, .text), .init(night(of: "Wednesday"), .label),
      .init(morning(of: "Wednesday"), .label), .init(halfHourEarlier, .label),
      .init(appsLockCount(1), .label), .init(appsLockCount(12), .label), .init(usualTime, .label),
      .init(alarm, .label), .init(secondAlarm, .label), .init(toBeSafe, .label),
      .init(changeTheDay, .button), .init(backToNormal, .button),
      .init(shared.writeTomorrowsTasks, .label),
      .init(shared.save, .button), .init(shared.next, .button),
    ] + mornings.map { .init($0.1, .label) } + kinds.map { .init($0.1, .button) }
  }
}

extension String {
  fileprivate var phrase: Phrase { Phrase(self) }
}
