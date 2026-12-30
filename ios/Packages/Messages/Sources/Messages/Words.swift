import Foundation
import Promises

/// Every sentence this package can say, so each can be read before it ships. The app's name is
/// handed in, because it lives in one place.
struct Words: Sendable {
  let appName: String

  // MARK: Times and counts

  static func time(_ time: TimeOfDay) -> String {
    if time.minutes == 0 { return "midnight" }
    if time.minutes == 720 { return "noon" }
    let hour = time.hour % 12 == 0 ? 12 : time.hour % 12
    let minute = time.minute < 10 ? "0\(time.minute)" : "\(time.minute)"
    return "\(hour):\(minute) \(time.hour < 12 ? "am" : "pm")"
  }

  static func duration(_ minutes: Int) -> String { "\(minutes / 60) h \(minutes % 60) min" }

  static func weekday(_ weekday: Int) -> String {
    let names = [
      "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday",
    ]
    return names[(weekday + 6) % 7]
  }

  // MARK: The lock

  var cannotLock: String { "\(appName) can’t lock your apps." }
  var accessOff: String { "iPhone turned off access. Tap to turn it back on." }
  var turnAccessOn: String { "Turn access back on" }
  var notChecked: String { "\(appName) hasn’t been able to check your lock." }
  var openToCheck: String { "Open \(appName) to make sure tonight works." }
  var lockedLate: String { "Apps locked late last night" }
  func late(_ at: String, _ minutes: Int) -> String { "\(at). That’s \(minutes) minutes late." }
  func nextLock(_ at: String) -> String { "Next lock, tomorrow \(at)" }
  func pausedUntil(_ day: String) -> String { "\(appName) is paused until \(day)" }
  var isPaused: String { "\(appName) is paused." }
  var unlocked: String { "Your apps are unlocked." }
  func openToLock(_ at: String) -> String { "After \(at), open \(appName) to lock them again." }
  var turnOn: String { "Turn on" }
  var onlyHome: String { "Apps lock only at home" }
  func lockedUntil(_ at: String) -> String { "Apps locked until \(at)" }
  var undo: String { "Undo" }
  func unlockedUntil(_ at: String) -> String { "Apps unlocked until \(at)" }
  func lockAt(_ at: String) -> String { "Apps lock at \(at)" }
  var lockNow: String { "Lock now" }
  var lockAppsNow: String { "Lock apps now" }
  var locksSoon: String { "Apps lock in 10 minutes" }
  var holdForMore: String { "Hold for more time, or to skip tonight." }
  var tenLater: String { "10 minutes later" }
  var skipTonight: String { "Skip tonight" }

  // MARK: Night and morning

  var cantSleep: String { "Can’t sleep?" }
  var getUp: String { "Get up for a while. Go back to bed when you’re sleepy." }
  func goOutside(_ by: String) -> String { "Go outside by \(by)" }
  var openTheCurtains: String { "Open the curtains" }
  var goOutsideWhenLight: String { "Go outside once it’s light" }
  var imOutside: String { "I’m outside" }
  func youSlept(_ minutes: Int) -> String { "You slept \(Self.duration(minutes))." }

  // MARK: The day and the evening

  func lastCoffee(_ by: String) -> String { "Last coffee by \(by)" }
  func leaveAt(_ at: String) -> String { "You usually leave at \(at), so it’s here before you go." }
  var ok: String { "OK" }
  func why(_ time: String) -> String { "Why \(time)?" }
  func freeUntil(_ at: String) -> String { "Free time until \(at)" }
  var dimLights: String { "Dim the lights" }
  func dimLightsAt(_ at: String) -> String { "Dim the lights at \(at)" }
  var writeTasks: String { "Write tomorrow’s tasks?" }
  func seeThem(_ at: String) -> String { "You’ll see them at \(at)." }
  var writeThem: String { "Write them" }
  var notTonight: String { "Not tonight" }
  static let sendFewer = "Send fewer"
  var notNow: String { "Not now" }

  // MARK: Cards

  func earlierTomorrow(_ minutes: Int) -> String { "Lock \(minutes) minutes earlier tomorrow" }
  func ranLater(_ nights: Int) -> String { "Your last \(nights) nights ran later" }
  var keepSaturday: String { "Keep Saturday within 1 hour" }
  func nap(before at: String) -> String { "Nap before \(at)" }
  var chargeAcross: String { "Charge it across the room" }
  var tryNoCoffee: String { "Try 10 days without afternoon coffee" }
  var clocksSunday: String { "The clocks change on Sunday" }
  var chooseApps: String { "Choose your apps again." }

  // MARK: Questions

  var coffeeQuestion: String { "Do you drink coffee or tea?" }
  var changesPlan: String { "Your answer changes your plan." }
  var leaveHomeQuestion: String { "When do you usually leave home?" }
  var helpsCoffee: String { "This helps \(appName) time coffee and mornings." }
  var soonerQuestion: String { "Do you fall asleep sooner\u{a0}now?" }
  var asFarQuestion: String { "Your lock is 90 minutes earlier now." }
  var keptQuestion: String { "You’ve kept your plan for 8 weeks." }
  func laterOnWeekends(_ minutes: Int) -> String {
    let hours = max(1, (minutes + 29) / 60)
    return "You wake up about \(hours) \(hours == 1 ? "hour" : "hours") later on weekends."
  }
  var wakesQuestion: String { "What wakes you up?" }
  var outsideQuestion: String { "Can you get outside in the morning?" }
  var anotherTimeQuestion: String { "Would another time or other apps fit better?" }
  var startEarlyQuestion: String { "Which days do you start early?" }
  var moreOrSteadierQuestion: String { "More sleep, or steadier sleep?" }
  var stillTrueQuestion: String { "Is this still true?" }
  var signsQuestion: String { "Do any of these happen to you?" }
  var notificationsQuestion: String { "Should \(appName) tell you if it can’t lock?" }
  var justTheLock: String { "Just the lock" }
  var wakesChanges: String { "Your mornings are planned around it." }
  var outsideChanges: String { "This decides if your morning has time outside." }
  var calendarQuestion: String { "Check your calendar for early starts?" }
  var calendarChanges: String { "It shows which nights to plan around." }
  var stepsQuestion: String { "Use your steps too?" }
  var stepsChange: String { "They fill in nights with no sleep record." }
  var appleHealthQuestion: String { "Use sleep and steps from Apple Health?" }
  var appleHealthChanges: String { "Your plan’s times can come from your own nights." }
  var howSleptQuestion: String { "How did you sleep last night?" }
  var well: String { "Well" }
  var badly: String { "Badly" }
  var timeTomorrow: String { "What time tomorrow?" }
  var saturday: String { "Tomorrow is Saturday, so your alarm can wait." }
  var freeTimeQuestion: String { "Was last night’s free time well spent?" }
  var yes: String { "Yes" }
  var no: String { "No" }
  var healthQuestion: String { "Do any of these apply to you?" }
  var healthDetail: String {
    "Changing sleep habits can be risky with some conditions. Your answer stays on your iPhone."
  }
  var reviewReadyLine: String { "Your weekly review is ready" }

  // MARK: Plan offers

  func earlyStart(_ lock: String, _ wake: String) -> String {
    "Lock at \(lock) and wake at \(wake)?"
  }
  var yesTonight: String { "Yes, for tonight" }
  var keepUsual: String { "Keep my usual times" }
  func lateTonight(_ lock: String) -> String { "Lock at \(lock) tonight?" }
  func lockAtButton(_ lock: String) -> String { "Lock at \(lock)" }
  func keep(_ at: String) -> String { "Keep \(at)" }
  var clocksForward: String { "Clocks go forward on Sunday." }
  var smallSteps: String { "Move it in small steps" }
  var keepTimes: String { "Keep my times" }
  func fromNowOn(_ at: String) -> String { "Lock at \(at) from now on?" }
  func wentWell(wantedMore: Bool) -> String {
    wantedMore
      ? "You wanted more sleep, and last week went well. Go to bed when you feel sleepy."
      : "Last week went well. Go to bed when you feel sleepy."
  }
  func moveLock(_ at: String) -> String { "Move your lock to \(at)?" }
  func moveIt(_ at: String) -> String { "Move it to \(at)" }
  var weekendsLater: String { "Lock later on Friday and Saturday?" }
  func weekdayLater(_ day: String) -> String { "Lock later on \(day)s?" }
  func ranLaterDays(_ day: String) -> String { "Your last 3 \(day)s have run later." }
  func lockOnDay(_ at: String, _ day: String) -> String { "Lock at \(at) on \(day)s" }
  func goBack(_ at: String) -> String { "Go back to \(at)" }
  func goBackQuestion(_ at: String) -> String { "Go back to locking at \(at)?" }

  func lockedEarlier(asleep: String) -> String {
    "Your apps have locked earlier for 2 weeks. You still fall asleep around \(asleep)."
  }
  func somethingAt(_ at: String) -> String {
    "You have something at \(at) tomorrow. Apps unlock when your alarm rings."
  }
  func ifNothing(_ at: String) -> String { "If you do nothing, apps lock at \(at)." }
  var stepsDetail: String {
    "\(appName) can move your lock 15 minutes earlier each night from Wednesday. "
      + "Your wake-up time stays."
  }

  // MARK: Messages to their phone only

  var reviewReady: String { "Your weekly review is ready." }
  var seeHow: String { "See how your plan is going." }
  var askAbout: String { "Can we ask you about \(appName)?" }
  var threeQuestions: String { "Three questions, whenever suits you." }
  var goToBed: String { "Go to bed." }
  var notYet: String { "Not yet" }
  /// Names stay on their phone, so a friend can be without one, such as on a new iPhone.
  func called(_ name: String) -> String {
    name.allSatisfy(\.isWhitespace) ? "Friend" : name
  }
  func turnIn(_ name: String) -> String { "\(name) wants to turn in together" }
  func tonightOnly(_ at: String) -> String { "At \(at), tonight only." }
  func gave(_ name: String) -> String { "\(name) gave you a window" }
  func yours(_ window: String) -> String { "\(window) is yours to keep." }
}
