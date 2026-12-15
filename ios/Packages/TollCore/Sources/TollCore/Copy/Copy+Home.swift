import Foundation

extension Copy {
  /// Home, in every state (the design canvas, amended by docs/design-brief.md).
  public enum Home {
    public static let settings = "Settings"
    /// Tonight's name on the back button of the screens it opens: the tab's name, since "Home" is
    /// also the place (D75).
    public static let backTitle = Tabs.tonight
    public static func nightPill(_ night: Int, of nights: Int) -> String {
      "Night \(night) of \(nights) free"
    }
    public static let lastNightPill = "Last free night tonight"
    /// What a tap on the free nights pill does, for VoiceOver (D75).
    public static let pillHint = "Shows your free nights and the price"

    public static let tonight = "Tonight"
    public static let today = "Today"
    /// Over the big time, what it means (D75): when the apps lock, until when they're locked.
    public static let locksAt = "Apps lock at"
    public static let locksTomorrowAt = "Apps lock tomorrow at"
    /// A start that isn't tonight: "Apps lock Monday at".
    public static func locksOn(_ day: String) -> String { "Apps lock \(day) at" }
    public static let blockedUntil = "Apps locked until"
    /// A pause is open (D67): until it ends, then the night goes on.
    public static let pausedUntil = "Paused until"
    public static func thenLockedUntil(_ time: String) -> String { "Then locked until \(time)" }
    /// Away in the night's hours: the big time is the night's end.
    public static let nightEndsAt = "Night ends at"
    public static let locksWhenHome = Strip.whenHome
    /// After the free nights (D70, D74): what's off is the app, said with its name.
    public static let isOff = "\(name) is off"
    public static let yourNight = Strip.yourNight
    public static let noBlocks = "Nothing scheduled"
    /// The way forward from "Nothing scheduled": the night's editor.
    public static let setNight = "Set your night"
    /// Tonight's one line about another block, while it's on (D68, #89).
    public static func otherBlockOn(_ block: String, until time: String) -> String {
      "\(block) on until \(time)"
    }
    /// A day block's own pause is open (D136): its line says so, with Lock again.
    public static func otherBlockPaused(_ block: String, until time: String) -> String {
      "\(block) paused until \(time)"
    }
    public static func otherBlocksOn(_ count: Int, until time: String) -> String {
      "\(count) blocks on until \(time)"
    }

    /// Where tonight's lock waits, before it starts (D140).
    public enum Where: Sendable { case atHome, whenHome, anywhere }
    /// Under "Apps lock at 10:15 pm": where, and when the apps open again (D140).
    public static func opensAt(_ time: String, place: Where) -> String {
      let lead =
        switch place {
        case .atHome: "At home"
        case .whenHome: "Once you're home"
        case .anywhere: "Anywhere"
        }
      return "\(lead) · apps open at \(time)"
    }
    /// Under "Apps locked until" at home. The pauses are said beside their dots, with their week.
    public static let youreHome = "You're home"
    /// A change to "Only when I'm home" held until the night ends (B-3, #129).
    public static func homeFromNextNight(_ on: Bool) -> String {
      on ? "Only at home from the next night" : "Anywhere from the next night"
    }
    public static let noUnlocksLeft = "No pauses left"
    /// The Tonight card that offers home, from the morning after the first night (D68, #102).
    public static let homeCard = "Only when I'm home?"
    public static let homeCardDetail = "Your night starts when you get home, not before."
    public static let setHome = "Set home"
    public static let notNow = Setup.notNow
    /// In the card's place after its "Not now", which is final (D137): every offer has a home there.
    public static let findInSettings = "You can find it in Settings later."
    public static let onNow = "On now"
    public static let notBlocking = "Nothing locked"
    public static let trialEnded = "Your free nights ended."
    public static let trialEndedToday = "Your free nights ended this morning."
    /// "Every night after" read as a charge each night.
    public static func onceEveryNight(_ price: String?) -> String {
      "\(capitalized(priceOnce(price))), for good"
    }
    public static let noBlockSpoken = "no block"
    /// A night that was due and didn't lock, and one that locked without Health's sleep (D138):
    /// what happened, never whose doing.
    public static let missedSpoken = "didn't lock"
    public static let noSleepSpoken = "locked, no sleep in Apple Health"
    public static let awaySpoken = "away, nothing locked"
    public static let offNight = "off"
    public static let noScreenTimeSpoken = "Screen Time off, nothing locked"
    public static let blockedSpoken = "locked"
    public static let aheadSpoken = "still to come"
    public static let now = "Now"
    public static func unlocksLeft(_ n: Int) -> String {
      n == 1 ? "1 pause left" : "\(n) pauses left"
    }
    /// The quiet capsule beside the dots (D61, D67).
    public static let pause = "Pause"
    /// The capsule's VoiceOver label: "Pause" alone has no object.
    public static let pauseSpoken = "Pause the lock"
    /// While a pause is open, on the hero: locks now, as the pause sheet's button does.
    public static let lockAgain = Door.lockAgain
    public static let turnBackOn = "Turn \(name) back on"

    public static let locationBanner = Setup.whileUsingFact
    /// D37: running without location is a fact, not a fault (#45).
    public static let fixInSettings = Copy.Setup.changeInSettings
    /// While Using, before iOS has asked for Always (D153): the one Always prompt, from here.
    public static let chooseAlways = Copy.Setup.alwaysTitle
    public static let screenTimeOffEyebrow = "Screen Time is off"
    /// The card above says how to turn it on; the hero says only what's true tonight.
    public static let screenTimeOffDetail = "Nothing locks tonight"
    /// Only when the state says something else (Dusk off): with the state saying it, the state's
    /// Turn on is the way back (#284).
    public static let screenTimeOffCard = "Screen Time is off for \(name), so nothing can lock."
    /// The state's Turn on, for VoiceOver.
    public static let turnOnScreenTime = "Turn on Screen Time"
    public static let turnOn = "Turn on"
    /// The night came back from its record without its apps (#140).
    public static let recoveredCard =
      "\(name) couldn't read its settings, so it kept your night without its apps."
    /// The night's apps can't be read back on this phone, as after a restore to a new one (D133).
    public static let appsLostCard = "\(name) can't read your night's apps on this iPhone."
    public static let chooseApps = Setup.chooseApps
    /// A TestFlight build older than the one that last wrote the state file (#140).
    public static let readOnlyCard =
      "This version of \(name) can't save changes until it's updated in TestFlight."
    /// Last night was due and didn't lock, and nothing the person did says why: Dusk's failure,
    /// and opening it set the schedules up again (D130). No blame, no "missed".
    public static let missedNightCard = "Last night didn't lock, and \(name) has set it up again."

    public static let thisWeek = "This week"
    public static let seeAll = "See all"
    /// Under a count of nights, never "of 7": a shortfall isn't shown (D65). Says what was counted,
    /// not "phone-free", which read as time off the phone (D75).
    public static func nightsLabel(_ n: Int) -> String {
      n == 1 ? "night with apps locked" : "nights with apps locked"
    }
    /// "Never mind" taps, about the person rather than the app's work (D65), in the founder's words.
    public static func putDownLabel(_ n: Int) -> String {
      n == 1 ? "time you chose sleep" : "times you chose sleep"
    }

    public static let blocks = "Blocks"
    public static let new = "New"
    public static let weekdays = "Weekdays"
    public static let weekends = "Weekends"
    public static let everyDay = "Every day"
    /// After the free nights, and a block that's switched off: nothing locks (D70). Never "Paused",
    /// which is the pause's word (D57, D67).
    public static let off = "Off"
    public static let weekendsDiffer = "Weekends differ"
    public static func shortDay(_ day: Weekday) -> String {
      ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][day.rawValue - 1]
    }

    /// "3 h 12 m", "45 m"; past a day, "2 d 7 h" rather than "55 h 12 m" (D75). Each number
    /// keeps its unit on its line (`unit`).
    public static func duration(_ seconds: TimeInterval) -> String {
      let minutes = max(0, Int(seconds / 60))
      if minutes >= 1440 {
        let hours = (minutes % 1440) / 60
        let days = unit(minutes / 1440, "d")
        return hours == 0 ? days : "\(days) \(unit(hours, "h"))"
      }
      return minutes >= 60 ? length(minutes: minutes) : unit(minutes, "m")
    }
  }
}

extension Copy {
  /// The tab bar (D63): Tonight is a glance, Your sleep the trends, Blocks the setup.
  public enum Tabs {
    public static let tonight = "Tonight"
    public static let sleep = "Your sleep"
    public static let blocks = "Blocks"
  }
}
