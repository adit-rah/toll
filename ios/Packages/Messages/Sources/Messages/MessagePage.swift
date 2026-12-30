import Promises

/// Every page a message opens, on a tap or from a button. One that the app doesn't have can't be
/// named without failing its test.
public enum MessagePage: String, CaseIterable, Sendable {
  /// Home, which is also where a lock that doesn't work is put right.
  case tonight
  case friends
  case goToBed = "go-to-bed"
  case turnInAsk = "turn-in-ask"
  case givenToYou = "window-given"
  case weeklyReview = "sunday"
  case offer
  case lockLater = "lock-later"
  case whyLastCoffee = "why-lastCoffee"
  case whyGoOutside = "why-goOutside"
  case whyDimLights = "why-dimLights"
  case usedSleep = "used-sleep"
  case usedCoffee = "used-coffee"
  case tasks
  case planForToday = "plan-for-today"
  case askAbout = "ask-about"
  case askCoffee = "ask-coffee"
  case askWakes = "ask-wakes"
  case askOutside = "ask-outside"
  case askLeaving = "ask-leaving"
  case askSaturday = "ask-saturday"
  case howSlept = "how-slept"
  case sleepyByDay = "sleepy-by-day"
  case healthCheck = "health-check"
  case tasksAsk = "tasks-ask"
  case freeTimeSpent = "free-time-spent"
  case testToday = "test-today"
  case testReady = "test-ready"
  case freeGap = "free-gap"
  case askSooner = "ask-sooner"
  case askAsFar = "ask-as-far"
  case yourMornings = "your-mornings"
  case askCalendar = "calendar-ask"
  case canUse = "can-use"
  case askUnlocks = "ask-unlocks"
  case startEarly = "start-early"
  case healthSigns = "health-signs"
  case justTheLock = "just-the-lock"
  case wantsMore = "ask-wantsMore"
  case stillIll = "still-ill"

  public var id: PageID { PageID(rawValue) }
}
