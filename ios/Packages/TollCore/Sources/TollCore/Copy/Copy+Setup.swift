import Foundation

extension Copy {
  /// The working name (decisions D35); every line that says it reads it from here.
  public static let name = "Dusk"
  /// "$9.99 once": every price on screen is the App Store's localized one and never written here,
  /// so a price set in App Store Connect needs no update (D34). Nil until StoreKit answers, and the
  /// line says "one purchase" instead.
  static func priceOnce(_ price: String?) -> String { price.map { "\($0) once" } ?? "one purchase" }
  static func capitalized(_ line: String) -> String {
    line.prefix(1).uppercased() + line.dropFirst()
  }

  /// Hours and minutes of a window: "8 h 30 m".
  public static func length(minutes: Int) -> String {
    let hours = unit(minutes / 60, "h")
    let rest = minutes % 60
    return rest == 0 ? hours : "\(hours) \(unit(rest, "m"))"
  }

  /// A number and its short unit joined by a no-break space, so a line that wraps at large text
  /// never leaves "m" alone under "2 h 5" (D139).
  static func unit(_ number: Int, _ unit: String) -> String { "\(number)\u{00A0}\(unit)" }

  /// "10:30 pm – 7:00 am", and "9:00 am – 5:00 pm" with whole hours: a time is written one way
  /// wherever it's a sentence or a row (D140). Only a chart's axis drops ":00" (`time(short:)`).
  public static func span(_ window: TimeWindow, in calendar: Calendar = .current) -> String {
    "\(time(window.start, in: calendar)) – \(time(window.end, in: calendar))"
  }

  /// The canvas's onboarding, as amended by docs/design-brief.md.
  public enum Setup {
    public static func step(_ index: Int, of count: Int) -> String { "Step \(index) of \(count)" }
    /// The night's block's stored name; people never see it as a block's name (D68).
    public static let nightName = "Night"
    public static let homeName = "Home"
    public static let `continue` = "Continue"
    public static let done = "Done"
    public static let tryAgain = "Try again"
    public static let openSettings = "Open Settings"

    /// Onboarding's rule (D152): each screen one idea, a title that says it, and at most one short
    /// sentence under it. What isn't needed to decide on a screen lives in Settings or comes later.
    public static let welcomeTitle = "Your nights, phone-free."
    public static let welcomeLine = "The apps that keep you up stop opening at night."
    public static func offerTitle(nights: Int) -> String { "\(nights) nights free" }
    /// Spec §7's deal. "No account" is on the purchase sheet's list (D152).
    public static func offerDetail(price: String?) -> String {
      "Then \(priceOnce(price)). No subscription."
    }

    /// When this phone's or Apple ID's free nights are used, or bought (#46, D78).
    public static let setUp = "Set up \(name)"
    public static let offerUsedTitle = "Free nights used"
    public static func offerUsedDetail(_ day: String, price: String?) -> String {
      "Ended \(day). \(capitalized(priceOnce(price))), no subscription."
    }
    public static let offerPurchasedTitle = "Purchased"
    public static let offerPurchasedDetail = "Every night is yours."
    public static let restore = "Already bought it? Restore"

    public static let weeknights = "Weeknights"
    public static let weekendNights = "Fri and Sat nights"
    public static let differentOnWeekends = "Different on weekends"
    /// Between the moon and the sun (D68): "10:30 pm – 7:00 am".
    public static func nightSpan(start: String, end: String) -> String { "\(start) – \(end)" }
    /// The night drawn as moon start – end sun (D68), read out in one line.
    public static func nightLabel(start: String, end: String) -> String {
      "Night, \(start) to \(end)"
    }

    public static let homeTitle = "Where do you sleep?"
    public static let currentLocation = "Your current location"
    public static let coversBuilding = "This building and the street around it"
    public static let movingDetail = "Drag the map to put home in the circle"
    public static let move = "Move"
    public static let homeLine = "Location only tells \(name) whether you're home. We never see it."
    /// iOS can take a few minutes to notice an arrival (decisions §5), so the night can start
    /// a little after the person is in. Said once, where home is set (D140).
    public static let arrivalLag = "Arriving home can take a few minutes to register."
    public static let thisIsHome = "This is home"
    public static let finding = "Finding where you are…"
    /// The map's one button before iOS has been asked (D133): the prompt follows a tap, never the
    /// screen opening.
    public static let findLocation = "Find my location"
    public static let noFix = "No exact location yet. Try again by a window or outside."
    public static let homeWithoutLocation =
      "\(homeStepOff) Turn it on in Settings to set home."
    public static let notNow = "Not now"
    public static let cancel = "Cancel"
    public static let mapLabel = "Map of where you are, with home drawn as a circle"
    public static let mapPin = "Home"

    /// Setup's home step (D153): where the phone is, filled in, one tap to keep it. Its one line
    /// says the one thing kept and where (spec §9); what location is for is iOS's prompt's own
    /// purpose string, under it.
    public static let homeStepTitle = "Is this home?"
    public static let homeStepLine = "\(name) keeps only this spot, and only on this iPhone."
    public static let yesThisIsHome = "Yes, this is home"
    public static let notHomeNow = "Not home right now"
    public static let skip = "Skip"
    public static let homeStepOff =
      "Location is off, so apps lock at your set times wherever you are."
    /// Home's circle, smallest first, each with what it covers (`TollConfig.home.radiusChoices`).
    public static let homeSizes = ["Small", "Medium", "Large"]
    public static let homeCovers = [
      "This building", coversBuilding, "A few streets around it",
    ]
    public static let homeSize = "Size"
    /// A home saved at a size the map doesn't offer (before D153): only what's sure.
    public static let homeCoversOther = "Home and the area around it"

    /// Onboarding asks for Screen Time alone (D68); location comes later, with home.
    public static let screenTimeTitle = "Allow Screen Time"
    public static let screenTime = "Screen Time"
    /// What it's for, on the step's row and in Settings (D140).
    public static let screenTimeWhy = "To lock apps at night"
    /// Where the most sensitive grant is made, what it doesn't give Dusk (D131): the step's one
    /// line (D152). That Dusk can't read the chosen apps' names either is on the privacy page.
    public static let screenTimePrivacy = "\(name) can't see which apps you use, or for how long."
    public static let locationTitle = "Allow location"
    public static let locationLine =
      "Apple asks next. With Always, your night starts when you get home."
    public static let location = "Location"
    public static let locationWhy = "So your night starts when you're home"
    public static let allow = "Allow"
    /// A permission's state, as Settings words it.
    public static let off = "Off"
    public static let on = "On"
    public static let always = "Always"
    public static let whileUsing = "While Using"
    public static let preciseLocation = "Precise Location"
    /// The row already says Off, and nothing locks without it; the note is only the way back.
    public static let screenTimeDenied = "Try again, or turn it on in Settings › Screen Time."

    public static let alwaysTitle = "Choose Always"
    public static let alwaysLine =
      "Location is set to While Using. With Always, your night starts only when you're home. Without it, your night starts and ends at its set times, wherever you are."
    public static let alwaysHeader = "Allow location access"
    public static let alwaysOptions = ["Never", "Ask Next Time", "While Using the App"]
    public static let alwaysChoice = "Always"
    public static let alwaysPath = "In Settings: \(name) › Location › Always."
    public static let alwaysLater = "Not now. Use the set times."

    /// About the night: onboarding and Tonight don't mention other blocks (D68).
    public static let locationOffTitle = "Your night keeps its set times"
    public static let whileUsingFact =
      "Location is set to While Using. Your night starts and ends at its set times, wherever you are."
    public static let approximateFact =
      "Precise Location is off. Your night starts and ends at its set times, wherever you are."
    public static let deniedFact =
      "Location is off. Your night starts and ends at its set times, wherever you are."
    public static let changeInSettings = "Change in Settings"

    public static let blockTitle = "What keeps you up?"
    public static let chooseApps = "Choose apps"
    public static let chooseMore = "Choose more"
    /// A whole category can catch an app someone needs at night (D133); said wherever the night's
    /// apps are picked, and the apps step's one line (D152).
    public static let categoryNote =
      "Leave out anything you need at night, like maps, rides or an authenticator."
    public static func tooMany(_ max: Int) -> String {
      "Up to \(max) apps and sites. Choose fewer, or a whole category."
    }

    public static let readyEyebrow = "You're set"
    /// The lock, which starts the gap before bed (D76); bed is on the night's picture.
    public static func readyLine(_ lock: String) -> String { "Apps lock at \(lock) tonight." }
    public static func readyNow(_ end: String) -> String { "From now until \(end)." }
    public static let anywhere = "Anywhere"
    public static let anywhereDetail = "At its set times, wherever you are"
    /// "2 categories · 2 apps": counts, because iOS never tells the app the names (D41).
    public static func blockedCount(categories: Int, apps: Int, sites: Int = 0) -> String {
      var parts: [String] = []
      if categories > 0 {
        parts.append(categories == 1 ? "1 category" : "\(categories) categories")
      }
      if apps > 0 { parts.append(apps == 1 ? "1 app" : "\(apps) apps") }
      if sites > 0 { parts.append(sites == 1 ? "1 site" : "\(sites) sites") }
      return parts.joined(separator: middleDot)
    }
    /// Welcome already said when they ended (D152).
    public static func freeNightsEnded(price: String?) -> String {
      let purchase = price.map { "\($0) purchase" } ?? "purchase"
      return "Nothing is locked until the \(purchase)."
    }
    /// What happens without buying is on the purchase sheet and the morning they end (D152).
    public static func freeUntil(_ day: String, price: String?) -> String {
      "Free until the morning of \(day), then \(priceOnce(price))."
    }
  }
}
