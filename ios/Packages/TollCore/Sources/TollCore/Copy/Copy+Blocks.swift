import Foundation

extension Copy {
  /// Blocks and the block editor (the design canvas; decisions D29).
  public enum Blocks {
    public static let title = "Blocks"
    public static func summary(
      categories: Int, apps: Int, sites: Int = 0, keptOpen: Int = 0
    ) -> String {
      let count = Setup.blockedCount(categories: categories, apps: apps, sites: sites)
      guard !count.isEmpty else { return "No apps" }
      return categories > 0 && keptOpen > 0 ? count + middleDot + "\(keptOpen) open" : count
    }
    public static let new = "New block"
    /// The other blocks folded into one row (#110).
    public static func otherBlocks(_ count: Int) -> String { "\(count) other blocks" }
    public static let showBlocksHint = "Double-tap to show each block."
    public static let hideBlocksHint = "Double-tap to fold them into one row."
    /// A row's hours and days under one clock: "6 pm – 7 pm, Weekdays", which wraps after the comma.
    public static func hoursOn(_ hours: String, days: String) -> String { "\(hours), \(days)" }
    public static let wholeCategory = "Whole category"
    /// A block whose apps can't be read back on this phone (D133): its row says what to do.
    public static let appsLost = "Choose apps again"
    /// Under the night's apps, as in setup: a whole category can catch an app needed at night.
    public static let nightAppsNote = Setup.categoryNote
    /// Always open (D140): apps inside a chosen category that stay open while it's locked.
    public static let keptOpenTitle = "Always open"
    public static let keptOpenNote =
      "Apps inside a category you chose that stay open, like a ride or messaging app."
    public static let chooseKeptOpen = "Choose apps to keep open"
    /// Beside D133's note, wherever a category is chosen: the way to keep one app of it open.
    public static let keptOpenHint = "Need one app from a category? Keep it open under Always open."
    public static func keptOpenUsed(_ used: Int, of max: Int) -> String { "\(used) of \(max)" }
    public static func keptOpenOver(_ max: Int) -> String {
      "Up to \(max) apps kept open in one block. Remove some to save."
    }
    /// At the end of the editor (D142): some of this block's apps are on another block whose hours
    /// overlap, where a pause of either can't open them. Apps (sites among them) and whole
    /// categories are counted apart.
    public static func shared(apps: Int, categories: Int, on names: [String]) -> String {
      let total = apps + categories
      let what =
        switch (apps, categories) {
        case (_, 0): "\(apps) of the apps you chose"
        case (0, _): "\(categories) of the categories you chose"
        default:
          "\(apps) \(apps == 1 ? "app" : "apps") and \(categories) "
            + "\(categories == 1 ? "category" : "categories") you chose"
        }
      let verb = total == 1 ? "is" : "are"
      let them = total == 1 ? "it" : "them"
      let both = names.count == 1 ? "both are" : "more than one is"
      return "\(what) \(verb) also on \(list(names)). A pause can't open \(them) while \(both) on."
    }
    public static let website = "Website"
    public static let appsAndSites = "Apps and sites"
    /// The schedules iOS lets the app keep (D40), in plain words: blocks with the same hours share one.
    public static let timeWindows = "Sets of hours"
    public static func used(_ used: Int, of max: Int) -> String { "\(used) of \(max)" }
    /// Under Blocks' list (the audit): each block's pauses are its own (D136).
    public static let pausesOwn = "Each block has its own pauses. A pause opens only its apps."

    // Pauses (D136): the editor's section.
    public static let pauses = "Pauses"
    public static let pausesAWeek = "Pauses a week"
    public static let pauseWait = "Wait first"
    public static let pauseLength = "Opens for"
    public static let pausesNone = "None"
    public static func pausesCount(_ n: Int) -> String { n == 0 ? pausesNone : "\(n)" }
    public static func seconds(_ n: Int) -> String { Settings.duration(n) }
    public static func minutes(_ n: Int) -> String { "\(n) min" }
    public static func minutesSpoken(_ n: Int) -> String { n == 1 ? "1 minute" : "\(n) minutes" }
    /// Under the section: when they come back, or what none means.
    public static func pausesNote(
      _ weekly: Int, config: TollConfig = .defaults, in calendar: Calendar = .current
    ) -> String {
      let day = Settings.weekdayName(config.unlocks.refillWeekday, in: calendar)
      return weekly == 0
        ? "No pauses: its block screen offers none. Calls and apps you didn't lock still work."
        : "They come back every \(day) at noon. A pause opens only this block's apps."
    }
    public static func blocksFull(_ max: Int) -> String { "Up to \(max) blocks." }
    public static func windowsFull(_ max: Int) -> String {
      "Up to \(max) sets of hours across all blocks."
    }
    /// "New block" while the sets of hours are used up: what frees one (the audit), since blocks with
    /// the same hours share a set (D40).
    public static func windowsFullHint(_ max: Int) -> String {
      "Up to \(max) sets of hours across all blocks. Give two blocks the same hours to free one."
    }
    /// Under the editor's From and Until (the audit): how long the hours are. The night's is its
    /// sleep, with the time apps lock around it (D76, #144).
    public static func length(minutes: Int) -> String { Copy.length(minutes: minutes) }
    public static func nightLength(minutes: Int, before: Int, after: Int) -> String {
      var parts = ["\(Copy.length(minutes: minutes)) asleep"]
      if before > 0 { parts.append(Gap.beforeBed(before)) }
      if after > 0 { parts.append(Fit.afterWaking(after)) }
      return parts.joined(separator: middleDot)
    }
    public static func onNowUntil(_ time: String) -> String { "until \(time)" }
    public static func thisBlock(_ n: Int) -> String { "This block: \(n) apps and sites" }
    public static func allBlocks(_ used: Int, of max: Int) -> String {
      "All blocks: \(used) of \(max)"
    }
    public static func overLimit(_ max: Int, remove: Int) -> String {
      "Up to \(max) apps and sites across all blocks. Remove \(remove) here or from another block."
    }

    public static let editTitle = "Edit block"
    public static func kindName(_ kind: Block.Kind) -> String {
      switch kind {
      case .sleep: night
      case .study: "Study"
      case .work: "Work"
      case .gym: "Gym"
      case .other: "Other"
      }
    }
    public static let name = "Name"
    /// The night's block is the user's nights, never a block called "Sleep" (D68).
    public static let night = "Night"
    public static let nightTitle = "Your nights"
    /// New block, before a kind is picked: the apps picker opens on the pick (#89).
    public static let kindLine = "Pick one, then choose its apps."
    public static let place = "Place"
    public static let anywhere = Setup.anywhere
    public static let hours = "Hours"
    public static let apps = "Apps to lock"
    public static let chooseApps = Setup.chooseApps
    public static let explainer = "During these hours, at this place, these apps won't open."
    public static let save = "Save block"
    public static let saveEdit = "Save"
    public static func saveAfter(_ time: String) -> String { "Save for after \(time)" }
    /// A held delete or edit, on the block's row (B-3, #49).
    public static func deletedAt(_ time: String) -> String { "Deleted at \(time)" }
    public static func changesAt(_ time: String) -> String { "Changes apply at \(time)" }
    public static func deleteHeld(_ block: String, until time: String) -> String {
      "\(block) is on until \(time). It's deleted then; until then its apps stay locked."
    }
    public static func deleteAt(_ time: String) -> String { "Delete at \(time)" }
    /// A block waiting for Always location (#63).
    public static let needsAlways = "Needs Always location"
    public static let waiting = "Waiting"
    public static func waitsForAlways(_ block: String, place: String) -> String {
      "\(block) waits for Always location to know when you're at \(place)."
    }
    public static let withoutAlwaysTitle = "Without Always location"
    public static func withoutAlwaysBody(_ block: String, place: String, span: String) -> String {
      "\(Copy.name) can't tell when you're at \(place). \(block) can run \(span) wherever you are, or wait until location is set to Always."
    }
    public static func onlyAt(_ place: String) -> String { "Only at \(place)" }
    public static let runAnyway = "Run anyway"
    /// D37: without Always and Precise every block runs on its hours wherever the user is (#49).
    public static func placeIgnored(_ block: String, span: String) -> String {
      "Location is set to While Using, so \(block) runs \(span) wherever you are."
    }
    /// Save says when changes apply ("Save for after 5:00 pm"); the note doesn't repeat it.
    public static func activeNote(_ block: String, until time: String) -> String {
      "\(block) is on until \(time)."
    }
    public static func nightActiveNote(until time: String) -> String {
      "Your night is on until \(time)."
    }
    public static func nightPlaceIgnored(span: String) -> String {
      "Location is set to While Using, so your night runs \(span) wherever you are."
    }
    public static let sleepStays = "Your nights can be changed but not deleted."
    /// The apps row while it's empty: why Save is off (the audit).
    public static let chooseAppsToSave = "Choose apps to save"
    public static let delete = "Delete block"
    public static func deleteTitle(_ block: String) -> String { "Delete \(block)?" }
    public static func deleteLine(_ items: String, place: String?) -> String {
      "Its \(items) stop being locked\(place.map { " at \($0)" } ?? ""). Your other blocks stay."
    }
    public static let cancel = "Cancel"
    public static let on = "On"
    /// The switch of a block other than the night (#161): while its hours run it can't be turned
    /// off; turned on inside them, it waits for the next start.
    public static func offAfter(_ time: String) -> String { "Can be turned off after \(time)" }
    public static func startsAt(_ when: String) -> String { "Starts at its next hours, \(when)" }
    public static let offLine = "Nothing locks on its hours while it's off"
    public static let cannotSwitchOff = "It can be turned off once its hours end."
    public static let changesLater = "Changes apply when this block ends."

    public static let whereTitle = "Where?"
    public static let search = "Search for a place"
    public static let currentLocation = Setup.currentLocation
    public static let usePlace = "Use this place"
    public static let useAnywhere = "Use anywhere"
    public static let anywhereNote =
      "With no place, this block starts and ends at its set times. Location isn't used."
    public static let building = "Building"
    /// Not "Block": that word is the app's (D57, one concept per word).
    public static let street = "Street"
    public static let campus = "Campus"

    public static let from = "From"
    public static let until = "Until"
    public static let days = "Days"
    public static let done = Setup.done
    public static func daySpan(_ days: Set<Weekday>) -> String {
      if days == Weekday.all { return Home.everyDay }
      if days == Weekday.weekdays { return "Mon–Fri" }
      if days == [.saturday, .sunday] { return "Sat–Sun" }
      return days.sorted().map(Home.shortDay).joined(separator: " ")
    }
    public static func dayLetter(_ day: Weekday) -> String {
      ["M", "T", "W", "T", "F", "S", "S"][day.rawValue - 1]
    }

    /// Over the night's day chips: a chip is the evening a night begins on, even when its sleep
    /// starts after midnight (the audit, D151).
    public static let nightsStarting = "Nights starting"
    /// Under them, which nights those are: "Sun–Thu night → Mon–Fri morning". A lone "S" could be
    /// either day, and Sunday-to-Thursday reads as Monday-to-Thursday on a Monday-first row. A
    /// wake from noon is the next day's afternoon or evening, not its morning: someone who sleeps
    /// in the day (D151).
    public static func nightSpan(
      _ days: Set<Weekday>, crossesMidnight: Bool, wake: ClockTime? = nil
    ) -> String? {
      guard !days.isEmpty else { return nil }
      if days == Weekday.all { return "Every night" }
      // Runs of days in a row, wrapping from Sunday to Monday.
      let order = Weekday.allCases
      guard let gap = order.firstIndex(where: { !days.contains($0) }) else { return nil }
      var runs: [(Weekday, Weekday)] = []
      for step in 1...7 {
        let day = order[(gap + step) % 7]
        guard days.contains(day) else { continue }
        if let last = runs.last, last.1.next == day {
          runs[runs.count - 1].1 = day
        } else {
          runs.append((day, day))
        }
      }
      runs.sort { $0.0 < $1.0 }
      func name(_ run: (Weekday, Weekday)) -> String {
        run.0 == run.1 ? Home.shortDay(run.0) : "\(Home.shortDay(run.0))–\(Home.shortDay(run.1))"
      }
      let starts = runs.map(name).joined(separator: ", ")
      guard crossesMidnight else { return starts }
      let ends = runs.map { name(($0.0.next, $0.1.next)) }.joined(separator: ", ")
      let part =
        switch wake?.hour ?? 0 {
        case ..<12: "morning"
        case ..<18: "afternoon"
        default: "evening"
        }
      return "\(starts) night → \(ends) \(part)"
    }

    public static func refused(
      _ error: CommandError, maxApps: Int, maxBlocks: Int, maxName: Int,
      maxKeptOpen: Int = TollConfig.defaults.blocks.maxKeptOpen
    ) -> String {
      switch error {
      case .tooManyApps: "Up to \(maxApps) apps and sites across all blocks."
      case .tooManyKeptOpen: keptOpenOver(maxKeptOpen)
      case .tooManyBlocks: "Up to \(maxBlocks) blocks."
      case .tooManyWindows:
        "Too many sets of hours across blocks. Use the same hours as another block."
      case .tooManyPlaces: "Too many places."
      case .invalidSchedule: "Choose hours at least 15 minutes long, on at least one day."
      case .invalidName: "Give it a name of up to \(maxName) characters."
      case .unknownPlace: "Choose the place again."
      case .sleepBlockCannotBeDeleted: sleepStays
      case .cannotSwitchOff: cannotSwitchOff
      case .noSleepBlock: "Your nights are already set."
      case .readOnly: Home.readOnlyCard
      case .cannotTurnOff: TurnOff.cannot
      case .door: ""
      }
    }
  }
}
