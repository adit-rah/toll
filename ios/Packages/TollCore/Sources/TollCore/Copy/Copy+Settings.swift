import Foundation

extension Copy {
  /// Settings (the design canvas).
  public enum Settings {
    public static let title = "Settings"
    public static let working = "Is everything working?"
    public static let screenTime = "Screen Time"
    public static let location = "Location"
    /// Each permission row says what it's for, in setup's words (D140).
    public static let screenTimeFor = Setup.screenTimeWhy
    public static let locationFor = Setup.locationWhy
    public static let health = "Apple Health"
    public static let healthFor = "Sleep only, read and never written"
    public static let on = "On"
    public static let off = "Off"
    public static let always = "Always"
    public static let whileUsing = "While Using"
    public static let approximate = "Approximate"
    /// The same entry as Tonight's home card (D68), kept after the card is dismissed.
    public static let onlyAtHome = "Only when I'm home"
    public static let onlyAtHomeOn = "On"
    public static let onlyAtHomeOff = "Off · runs wherever you are"
    /// A change made during the night waits for it to end (B-3), and the row says when.
    public static func onlyAtHomeFrom(_ on: Bool, _ time: String) -> String {
      "\(on ? onlyAtHomeOn : off) from \(time)"
    }
    /// The latest night the block ran (`PastNight.latest`), with its day.
    public static let lastNight = "Last night"
    public static func lastNightSpan(day: String, _ from: String, _ until: String) -> String {
      "\(day) \(from) – \(until)"
    }
    public static let notYet = "Not yet"

    public static let yourWeek = "Your week"
    public static let freeNights = "Free nights"
    /// The pill's words: tonight's night hasn't ended, so it isn't "used" yet (spec §3, #48).
    public static func night(_ night: Int, of nights: Int) -> String {
      "Night \(night) of \(nights)"
    }
    public static let purchased = "Purchased"
    public static let purchasedDetail = "Every night, for good"
    /// The link to the purchase: its price, or what it does until StoreKit has said the price.
    public static func once(_ price: String?) -> String { price.map { "\($0) once" } ?? keepIt }
    public static let app = "App"
    public static let testingOnly = "Testing only · removed before launch"
    public static let keepIt = Purchase.keep
    public static let restore = Purchase.restore
    public static let restored = "Purchase restored."

    public static let appearance = "Appearance"
    /// Under Appearance: which choice is the default (D140).
    public static let appearanceDefault = "Dark is the default"
    /// Dusk's copy of the nights in the Keychain (D143, D147): on by default; off erases it.
    public static let keepNights = "Keep a copy of your nights"
    public static let keepNightsOn =
      "In your iCloud Keychain, for a reinstall or a new iPhone. Not your sleep from Health"
    public static let keepNightsOff = "Only on this iPhone, and deleted with Dusk"
    public static let dark = "Dark"
    public static let light = "Light"
    public static let matchPhone = "Match iPhone"

    public static let help = "Help"
    /// What stays open at night (D140): what Screen Time never locks, what wasn't chosen, and
    /// what a block keeps open inside its categories.
    public static let staysOpen = "What stays open at night"
    public static func staysOpenDetail(kept: Int) -> String {
      kept == 0
        ? "Calls, alarms and apps you didn't choose"
        : "Calls, alarms and \(kept == 1 ? "1 app" : "\(kept) apps") you keep open"
    }
    public static let staysOpenAlways =
      "Phone calls, alarms and Emergency SOS work at any hour, whatever is locked."
    public static let staysOpenUnchosen =
      "Apps and sites you didn't choose stay open. Only those on your blocks lock."
    public static let staysOpenHow =
      "Inside a category you chose, a block can keep an app open: open the block's apps on Blocks and choose under Always open."
    public static let staysOpenKept = "Kept open inside a category"
    public static let howItWorks = "How it works"
    /// Built from `TollConfig`, so the numbers can't drift from what the app does (#52), with the
    /// night's own count of pauses where it's known (D136).
    public static func howItWorksLines(
      _ config: TollConfig = .defaults, nightPauses: Int? = nil, in calendar: Calendar = .current
    ) -> [String] {
      let day = weekdayName(config.unlocks.refillWeekday, in: calendar)
      let weekly = nightPauses ?? config.unlocks.max
      let pause =
        weekly == 0
        ? "Your night allows no pauses. You can choose some on Blocks."
        : "A pause opens the night's locked apps for \(config.door.minutes) minutes, after \(wait(config.door.waitSeconds)). You get \(weekly) a week, back every \(day) at noon. You can choose how many, or none, on Blocks."
      return [
        "During your night, the apps you chose don't open. Everything else works.",
        "With home set and location on Always, your night starts once you're home. Otherwise it starts and ends at its set times, wherever you are.",
        aroundSleep(config, day: day),
        pause,
        "Other blocks work the same way, on their own hours, with their own pauses. A pause opens only its block's apps.",
        // What to expect (D133), moved here from setup's apps step and Ready (D152).
        "A locked app says when it opens, and offers a pause.",
        "The first few nights may feel harder than later ones.",
      ]
    }

    /// The buffers and their weekly rule (D76, #144), which runs with Dusk closed (#127).
    static func aroundSleep(_ config: TollConfig, day: String) -> String {
      let step =
        config.gap.step == config.after.step ? "\(config.gap.step) min" : "a step"
      return
        "Apps lock a while before you fall asleep and stay locked a while after you wake. Set to grow with you, each can change every \(day) at noon: \(step) longer after a week with few pauses in it, \(step) shorter after one with \(config.gap.hardPauses) or more."
    }

    static func wait(_ seconds: Int) -> String {
      guard seconds % 60 == 0 else { return "a \(seconds)-second wait" }
      return seconds == 60 ? "a one-minute wait" : "a \(seconds / 60)-minute wait"
    }

    /// "30 seconds", "1 minute", "5 minutes".
    static func duration(_ seconds: Int) -> String {
      guard seconds % 60 == 0 else { return "\(seconds) seconds" }
      return seconds == 60 ? "1 minute" : "\(seconds / 60) minutes"
    }

    /// A weekday's name in the phone's language, by `Calendar` numbering (1 is Sunday): 4 January
    /// 2026 was a Sunday.
    static func weekdayName(_ weekday: Int, in calendar: Calendar) -> String {
      let day = calendar.date(
        from: DateComponents(year: 2026, month: 1, day: 3 + weekday, hour: 12))
      return day.map { Copy.weekday($0, in: calendar) } ?? ""
    }
    /// Settings › Sleep help (D134): what Dusk isn't, where to go for trouble sleeping that keeps
    /// coming back, and what to do when awake in bed. Calm, and only here, never in setup.
    public static let sleepHelp = "Sleep help"
    public static let sleepHelpLines = [
      "Dusk isn't a treatment for insomnia or any other sleep disorder.",
      "If trouble sleeping keeps coming back, talk to a doctor. Ask about CBT-I, cognitive behavioural therapy for insomnia.",
      "Awake in bed for a while? Get up and do something quiet in dim light. Go back to bed when you feel sleepy.",
    ]
    public static let privacy = "Privacy"
    public static let privacyLine = "No servers. We never see your data"
    public static let contact = "Contact"
    public static let log = "Activity log"
    public static let logEmpty = "Nothing yet."
    /// Testing only, with the transition log: the night records as a file (#51).
    public static let shareNights = "Share night records"
    public static let version = "Version"
    public static func versionLine(_ number: String) -> String { "\(version) \(number)" }

    public static func line(_ line: ActivityLine, in calendar: Calendar = .current) -> String {
      switch line {
      case .transition(let transition): self.line(transition, in: calendar)
      case .store(let note): self.line(note, in: calendar)
      }
    }

    /// StoreKit's lookup came back empty, with no error to quote.
    public static let noProduct = "no product returned"

    /// "Dec 2, 2026 9:14 PM · App Store lookup · no product returned": StoreKit's words, for
    /// testers.
    public static func line(_ note: StoreNote, in calendar: Calendar = .current) -> String {
      [
        stamp(note.at, in: calendar), "App Store \(note.problem.stage.rawValue)",
        note.problem.detail ?? noProduct,
      ].joined(separator: middleDot)
    }

    private static func stamp(_ date: Date, in calendar: Calendar) -> String {
      let day = date.formatted(
        Date.FormatStyle(
          date: .abbreviated, time: .omitted, calendar: calendar, timeZone: calendar.timeZone))
      return "\(day) \(time(date, in: calendar))"
    }

    public static func line(_ transition: Transition, in calendar: Calendar = .current) -> String {
      let result = transition.blockOn ? "on" : "off"
      let home = transition.home.map { $0 ? "home" : "away" } ?? "home ?"
      let window = transition.inWindow ? "window" : "no window"
      let change = transition.changed ? "→ \(result)" : "= \(result)"
      let door = transition.door.map { "pause \($0.rawValue)" }
      let blocks = transition.active.map { "blocks \($0.map(\.raw).joined(separator: ","))" }
      let access = transition.screenTime == false ? "Screen Time off" : nil
      return
        ([
          stamp(transition.at, in: calendar), transition.cause.rawValue, change, home,
          window,
        ] + [door, blocks, access].compactMap { $0 }).joined(separator: middleDot)
    }
  }
}
