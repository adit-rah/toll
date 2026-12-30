import Foundation
import Promises
import Words

/// What Sunday, the Sleep tab and "Something isn't working" say. Pictures' words are letter for
/// letter.
public struct SundayWords: WordBook {
  public let name: AppName
  let shared: SharedWords

  public init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  public init() { self.init(name: .current) }

  // MARK: The week that was

  func lockedOn(_ locked: Int, of known: Int) -> Phrase {
    "Your apps locked on \(locked) of \(known)\u{a0}\(known == 1 ? "night" : "nights").".phrase
  }
  func gotUp(_ at: String, _ near: Int, of days: Int) -> Phrase {
    "You got up near \(at) on \(near) of \(days)\u{a0}days.".phrase
  }
  var changedNothing: Phrase { "\(name) didn’t change anything this\u{a0}week.".phrase }
  var firstWeek: Phrase { "Your first week shows here on Sunday.".phrase }
  var nothingToCheck: Phrase { "Until then, there’s nothing to\u{a0}check.".phrase }
  var gotUpChart: Phrase { "When you got up, day by day.".phrase }

  var yourWeek: Phrase { "Your week".phrase }

  // MARK: Free time

  func hadFree(_ minutes: Int) -> Phrase {
    let length = Format.length(minutes: minutes)
    return Phrase(
      "You had \(length.text) of free time.", spoken: "You had \(length.voice) of free time.")
  }
  func moreThanLastWeek(_ minutes: Int, mostly days: [String]) -> Phrase {
    let length = Format.length(minutes: minutes).text
    let on = days.count == 2 ? ", mostly on \(days[0]) and \(days[1])" : ""
    return "That’s \(length) more than last week\(on).".phrase
  }
  func lessThanLastWeek(_ minutes: Int) -> Phrase {
    "That’s \(Format.length(minutes: minutes).text) less than last week.".phrase
  }
  var sameAsLastWeek: Phrase { "That’s the same as last week.".phrase }
  var freeChart: Phrase { "How long your free time was, day by day.".phrase }

  // MARK: Unlocks

  var fitBetter: Phrase { "Would another time or other apps fit better?".phrase }
  var anotherTime: Phrase { "Another time".phrase }
  var otherApps: Phrase { "Other apps".phrase }

  // MARK: The first Sunday

  func isRight(_ at: String) -> Phrase { "Is \(at) about right?".phrase }
  var tooEarly: Phrase { "Too early".phrase }
  var chooseLater: Phrase { "Choose a later time".phrase }
  var aboutRight: Phrase { "About right".phrase }
  var tooLate: Phrase { "Too late".phrase }
  var chooseEarlier: Phrase { "Choose an earlier time".phrase }

  // MARK: Lying awake

  var oneQuestion: Phrase { "One question".phrase }
  /// The one place the question's words are.
  var awake: Phrase { "Are you awake longer at night, or worrying more about sleep?".phrase }

  // MARK: The one change

  func lockEarlier(_ minutes: Int) -> Phrase {
    "Lock apps \(minutes)\u{a0}minutes earlier?".phrase
  }
  var wantedMore: Phrase { "You said you want more sleep, and last week went\u{a0}well.".phrase }
  var wentWell: Phrase { "Last week went well.".phrase }
  var whenSleepy: String { "Go to bed when you feel sleepy." }
  func yesAt(_ at: String) -> Phrase { "Yes, at \(at)".phrase }
  var fromTonight: Phrase { "From tonight".phrase }
  var fromTomorrow: Phrase { "From tomorrow".phrase }
  var keepPlan: Phrase { "Keep the plan as it is".phrase }
  var enoughEarlier: Phrase { "That’s enough".phrase }
  var wontAsk: Phrase { "\(name) won’t ask again for 4 weeks".phrase }
  var somethingIsntWorking: Phrase { "Something isn’t working".phrase }

  var staysAsItIs: Phrase { "Your plan stays as it is".phrase }
  var staysTheSame: Phrase { "Your plan stays the same.".phrase }
  var afternoons: Phrase { "How do you feel in the afternoons?".phrase }
  var aMonthAgo: Phrase { "Compared with a month\u{a0}ago.".phrase }
  var moreAwake: Phrase { "More awake".phrase }
  var sameFeeling: Phrase { "About the same".phrase }
  var moreTired: Phrase { "More tired".phrase }
  func lockStayed(_ at: String) -> Phrase { "Your lock stayed at\u{a0}\(at).".phrase }
  func lockMovedFrom(_ was: String, to: String) -> Phrase {
    "Your lock moved from \(was) to\u{a0}\(to).".phrase
  }
  func wasIll(_ nights: Int) -> Phrase {
    "You were ill for \(Format.nights(nights)). \(name) left those\u{a0}out.".phrase
  }
  func summary(_ month: String) -> Phrase { "See your \(month) summary".phrase }
  func longer(_ minutes: Int) -> Phrase {
    "You sleep \(Format.minutes(minutes)) longer\u{a0}now.".phrase
  }
  var before: Phrase { "12 weeks before \(name)".phrase }
  var lastTwelve: Phrase { "Last 12 weeks".phrase }
  var notSure: Phrase {
    "\(name) can’t be sure it’s the reason. The season, work or something else may have\u{a0}helped."
      .phrase
  }
  var aboutTheSameSleep: Phrase { "Your sleep is about the\u{a0}same.".phrase }
  var compared: Phrase {
    "\(name) compared the last 12\u{a0}weeks with the 12\u{a0}weeks before you started. It can miss small\u{a0}changes."
      .phrase
  }
  var notes: Phrase { "Notes for your appointment".phrase }
  var keepMyPlan: Phrase { "Keep my plan".phrase }
  var changeSomething: Phrase { "Change something".phrase }
  var tryNext: Phrase { "What would you like to try next?".phrase }

  // MARK: Why there's no change

  func why(_ still: HoldingStill?) -> Phrase {
    let said =
      switch still {
      case nil, .nothingToChange: "\(name) isn’t suggesting a change to your plan this week."
      case .newChangeSettling: "\(name) is waiting a while before it suggests another change."
      case .testRunning: "A 10-day test is running, so your plan stays as it is."
      case .trip: "You’re away or have just changed time zones, so your plan stays as it is."
      case .situation: "\(name) isn’t suggesting changes just now."
      case .notEnoughNights: "\(name) needs a few more nights before it suggests anything."
      case .theyChoseByHand: "You set your own lock time lately, so \(name) is leaving it there."
      case .asFarAsItGoes: "\(name) won’t move your lock any earlier."
      case .wentBack: "\(name) won’t suggest an earlier night again."
      }
    return said.phrase
  }
  var heldThisWeek: Phrase { "\(name) won’t suggest an earlier night this week.".phrase }

  // MARK: Just the lock

  var justTheLock: Phrase { "Just the lock".phrase }
  var justTheLockLead: Phrase {
    "\(name) locks your apps at the times you choose, and leaves your sleep alone.".phrase
  }
  var justTheLockPoints: [Phrase] {
    [
      "No plan, suggestions or questions".phrase, "No sleep times or alarms".phrase,
      "“It’s urgent” still works at any hour".phrase,
    ]
  }
  var useJustTheLock: Phrase { "Use just the lock".phrase }
  var keepWholePlan: Phrase { "Keep the whole plan".phrase }

  // MARK: Done

  var saved: Phrase { "Saved.".phrase }
  func locksAt(_ at: String, tonight: Bool) -> Phrase {
    "Apps lock at \(at) from\u{a0}\(tonight ? "tonight" : "tomorrow").".phrase
  }
  func locksAt(_ at: String, on day: String) -> Phrase {
    "Apps lock at \(at) from\u{a0}\(day).".phrase
  }
  func nextReview(_ day: String) -> Phrase {
    "You can change it any time. Your next review is on Sunday, \(day).".phrase
  }

  // MARK: Something isn't working

  var whatIsnt: Phrase { "What isn’t working?".phrase }
  var cantSleep: Phrase { "I can’t fall asleep that early".phrase }
  var movesLater: Phrase { "\(name) moves your night 15 minutes later".phrase }
  var mornings: Phrase { "The mornings are too early".phrase }
  var anotherWakeUp: Phrase { "Choose another wake-up time".phrase }
  var appsLater: Phrase { "I need my apps later".phrase }
  var changeTheLock: Phrase { "Change the lock".phrase }
  var daysChanged: Phrase { "My days have changed".phrase }
  var newJob: Phrase { "New job, baby, travel or illness".phrase }
  var awakeALot: Phrase { "I’m awake a lot at night".phrase }
  var leavesSleep: Phrase { "\(name) leaves your sleep alone".phrase }

  // MARK: Sooner

  var sooner: Phrase { "Do you fall asleep sooner\u{a0}now?".phrase }
  func lockedEarlier(_ minutes: Int, weeks: Int) -> Phrase {
    "Your apps have locked \(minutes)\u{a0}minutes earlier for\u{a0}\(weeks)\u{a0}\(weeks == 1 ? "week" : "weeks")."
      .phrase
  }
  var yesSooner: Phrase { "Yes, sooner".phrase }
  var aboutTheSame: Phrase { "About the same".phrase }
  var lieLonger: Phrase { "I lie awake longer".phrase }
  var nothingToAsk: Phrase { "Nothing to ask right now".phrase }

  // MARK: The Sleep tab

  var yourSleep: Phrase { "Your sleep".phrase }
  var yourPlan: Phrase { "Your plan".phrase }
  func next(_ what: String) -> Phrase { "Next: \(what)".phrase }
  /// The plan's next line as it's said after "Next:". Nil for a line that isn't an evening's.
  func nextName(_ kind: PlanLineKind, _ at: String) -> String? {
    switch kind {
    case .lastCoffee: "last coffee by \(at)"
    case .dimLights: "dim the lights at \(at)"
    case .freeTime: "free time at \(at)"
    case .tomorrowsTasks: "tomorrow’s tasks at \(at)"
    case .lock: "apps lock at \(at)"
    case .reminder: "a reminder at \(at)"
    case .alarm, .goOutside, .unlock: nil
    }
  }
  var soFar: Phrase { "Your plan so far".phrase }
  func changes(_ count: Int, since month: String) -> Phrase {
    "\(count)\u{a0}\(count == 1 ? "change" : "changes") since \(month)".phrase
  }
  var howSleepWorks: Phrase { "How sleep works".phrase }
  // No number: how many stops there are depends on the plan.
  var oneDay: Phrase { "One day, at your own\u{a0}times".phrase }
  func fellAsleep(_ at: String) -> Phrase {
    "This week you usually fell asleep around \(at).".phrase
  }
  var cantSee: Phrase { SharedWords(name: name).cantSeeSleep }
  var needsWatch: Phrase { SharedWords(name: name).needsWatch }
  var reviews: Phrase { "Weekly reviews".phrase }
  func lastReview(_ day: String) -> Phrase { "Last one: Sunday, \(day)".phrase }
  var tenDayTests: Phrase { "10-day tests".phrase }
  var noneRunning: Phrase { "None running".phrase }
  func dayOf(_ day: Int, _ all: Int) -> Phrase { "Day \(day) of \(all)".phrase }
  var whereTodayWent: Phrase { "Where today went".phrase }
  var help: Phrase { "Help with sleep".phrase }
  var midnight: Phrase { "midnight".phrase }
  var asleepChart: Phrase { "When you fell asleep, night by night.".phrase }

  public var lines: [Line] {
    let stills: [HoldingStill?] = [
      nil, .nothingToChange, .newChangeSettling, .testRunning, .trip, .situation,
      .notEnoughNights, .theyChoseByHand, .asFarAsItGoes, .wentBack,
    ]
    let ats = ["12:35\u{a0}am", "midnight", "noon"]
    let headlines =
      [
        firstWeek, lockEarlier(15), tryNext, justTheLock, whatIsnt, sooner, nothingToAsk, yourSleep,
        yourWeek, oneQuestion, staysAsItIs, staysTheSame, saved, afternoons, longer(125),
        aboutTheSameSleep,
      ] + ats.flatMap { [gotUp($0, 7, of: 7), isRight($0), locksAt($0, tonight: false)] }
      + [lockedOn(0, of: 1), lockedOn(7, of: 7), locksAt("12:35\u{a0}am", on: "September\u{a0}30")]
    let texts =
      [
        awake, heldThisWeek, changedNothing, nothingToCheck, wantedMore, wentWell, justTheLockLead,
        nextReview("September\u{a0}30"), lockedEarlier(15, weeks: 1),
        lockedEarlier(90, weeks: 12), cantSee, needsWatch, gotUpChart, asleepChart,
        aMonthAgo, wasIll(31), notSure, compared, lockStayed("12:35\u{a0}am"),
        lockMovedFrom("12:35\u{a0}am", to: "12:20\u{a0}am"),
      ] + justTheLockPoints + ats.map(fellAsleep) + stills.map(why)
    let buttons =
      [
        tooEarly, chooseLater, aboutRight, tooLate, chooseEarlier, fromTonight, fromTomorrow,
        keepPlan, enoughEarlier, somethingIsntWorking, useJustTheLock, keepWholePlan, cantSleep,
        mornings,
        anotherWakeUp, appsLater, changeTheLock, daysChanged, newJob, awakeALot, yesSooner,
        aboutTheSame, lieLonger, moreAwake, sameFeeling, moreTired, keepMyPlan, changeSomething,
        summary("September"),
      ] + ats.map(yesAt)
    let kinds = PlanLineKind.allCases.compactMap { nextName($0, "12:35\u{a0}am") }
    let labels =
      kinds.map(next) + [
        yourPlan, soFar, changes(1, since: "September"),
        changes(12, since: "September"), howSleepWorks, oneDay, reviews,
        lastReview("September\u{a0}30"), tenDayTests, noneRunning, dayOf(10, 10), whereTodayWent,
        help, midnight, wontAsk, movesLater, leavesSleep, before,
        lastTwelve,
      ]
    return headlines.map { Line($0, .headline) } + texts.map { Line($0, .text) }
      + buttons.map { Line($0, .button) } + labels.map { Line($0, .label) }
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
}
