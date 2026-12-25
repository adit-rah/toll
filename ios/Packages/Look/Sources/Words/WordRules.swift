import Foundation

/// The wording rules as patterns, and the longest each place takes.
enum Rules {
  static let headline = 44
  static let text = 150
  static let button = 36

  static func limit(_ place: Place) -> Int? {
    switch place {
    case .headline, .notificationTitle: headline
    case .text, .notificationBody: text
    case .button: button
    case .label, .widget, .friend: nil
    }
  }

  struct Rule: Sendable {
    let fault: WordCheck.Fault
    let pattern: NSRegularExpression?
    let places: Set<Place>

    init(
      _ fault: WordCheck.Fault, _ pattern: String, anyCase: Bool = true,
      at places: Set<Place> = Set(Place.allCases)
    ) {
      self.fault = fault
      self.places = places
      self.pattern = try? NSRegularExpression(
        pattern: pattern, options: anyCase ? [.caseInsensitive] : [])
    }

    func applies(_ place: Place) -> Bool { places.contains(place) }

    func matches(_ text: String) -> Bool {
      let all = NSRange(text.startIndex..., in: text)
      return pattern?.firstMatch(in: text, range: all) != nil
    }
  }

  private static let numbers =
    "one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|half"
  private static let many = "two|three|four|five|six|seven|eight|nine|ten|eleven|twelve"
  /// What gets counted, so the number before it isn't a time.
  private static let counted =
    "minute|hour|night|day|week|month|year|unlock|app|time|person|people|note|window|answer"
    + "|friend|task|evening|morning|lock|second"
  private static let months =
    "January|February|March|April|May|June|July|August|September|October|November|December"
  /// The app's own voice. A button, a choice or a row may be the person's.
  private static let appVoice: Set<Place> = [
    .headline, .text, .widget, .notificationTitle, .notificationBody, .friend,
  ]

  static let all: [Rule] = shapes + words

  private static let shapes: [Rule] = [
    Rule(
      .timeAsWord,
      #"\b(?:at|after|before|by|until|around|to|from)\s+(?:"# + numbers
        + #")\b(?!\s+(?:minute|hour|night|day|week|person|app|of|place|contact))"#),
    Rule(.timeWithoutAmPm, #"\b\d{1,2}:\d\d\b(?!\s*(?:am|pm))|\b\d{1,2}(?::\d\d)?(?:am|pm)\b"#),
    Rule(
      .bareNumber,
      #"\b(?:at|after|before|by|until)\s+\d{1,2}\b"#
        + #"(?!\s*(?:am\b|pm\b|:|h\b|min\b|(?:more\s+)?(?:"# + counted + #")s?\b))"#),
    Rule(.twelveOClock, #"(?<![:\d])12(?::00)?\s*(?:am|pm)\b"#),
    Rule(.rangeWithDash, #"\d(?:\s*[ap]m)?\s*[–-]\s*\d{1,2}(?::\d\d|\s*[ap]m)"#),
    Rule(.lengthWithoutMin, #"\b\d+ h \d\d\b(?! ?min)|\b\d+h(?:\s?\d+m?)?\b|\b\d+m\b"#),
    Rule(
      .countAsWord,
      #"\b(?:"# + many
        + #"|a few)\s+(?:apps|minutes|hours|nights|days|weeks|seconds|locks|unlocks)\b"#
        + #"|\bone app\b"#),
    Rule(
      .dayAsOrdinal,
      #"\b(?:the|"# + months + #") \d{1,2}(?:st|nd|rd|th)\b|\b(?:mon|tues|satur|sun)day week\b"#),
    Rule(.testDayAlone, #"^day \d+\.?$"#),
    Rule(
      .nounIs,
      #"\b(?!(?i:it|that|what|who|there|here|he|she|let|how|when|where)\b)"#
        + #"\w+’s (?:off|on|up|down|open|locked|asleep|ready|still|not|a|the)\b"#,
      anyCase: false),
    Rule(.punctuation, #"^(?!“).*[!…—]"#),
    Rule(.twoPartHeadline, #"[.?]\s+\S"#, at: [.headline, .notificationTitle]),
    Rule(
      .appSaysI, #"^(?!“).*(?:(?<!CBT-)\bI(?:’ll|’ve|’m|’d)?\b|\b[Mm]y\b|\bme\b)"#,
      anyCase: false, at: appVoice),
    Rule(
      .staleIfLate,
      #"\bin \d+ ?(?:h|hours?|min|minutes?)\b|"#
        + #"\b\d+ ?(?:h|hours?|min|minutes?) (?:left|to go|until (?:the )?lock)\b"#,
      at: [.widget]),
    // What they did may be said; what they're doing is a guess.
    Rule(
      .aboutFriend,
      #"\b(?:online|active|awake|last seen|seen|asleep|sleeping|in bed|he|she|his|her)\b|"#
        + #"\b(?:went|gone|going) to (?:sleep|bed)\b"#,
      at: [.friend]),
  ]

  private static let words: [Rule] = [
    banned(
      #"\bapps? (?:is|are|fall) asleep\b|\bwakes? up\b(?=.*app)|apps? (?:go(?:es)? to )?sleep"#,
      "locked or unlocked"),
    banned(#"\bsun(?:set|rise)?\b|\bput (?:it|the phone|them) down\b"#, "lock"),
    banned(#"\bbeat\b|\bbet\b|\bdare\b|\bguess(?:ed|es)?\b"#, "estimate or choose"),
    banned(#"\bseal(?:ed)?\b|\benvelope\b"#, "start or results"),
    banned(#"\btill\b"#, "until"),
    banned(#"\bokay\b"#, "OK"),
    banned(#"\bmum\b|\bfancy\b|\bcheers\b"#, "a plain word"),
    banned(#"\bstuff\b"#, "its name"),
    // "Things" is only wrong where it stands for tasks.
    banned(
      #"\b(?:your|my|tomorrow’s) things\b|\badd (?:a )?things?\b|^things$|"#
        + #"\bthings (?:to do|for tomorrow|on your mind|in your head)\b"#,
      "tomorrow’s tasks"),
    banned(
      #"\btakes (?:about |only |just )?(?:a few |a |\d+ )(?:seconds?|minutes?|moments?)\b|"#
        + #"\b(?:seconds?|minutes?) to set up\b|\bquick (?:and easy )?(?:setup|set up|step)\b|"#
        + #"\bquick and easy\b|\bit’s easy\b|\bsimply\b"#,
      "what they get, not how quick it is"),
    banned(#"\bstreak\b|\bmissed\b|\bdoor\b"#, "what happened"),
    // "Leave this app open" and "Open sea" are fine: it's apps, or a named app, being open or closed.
    banned(
      #"\bapps? (?:is|are|stays?|will be|will) (?:now |still )?(?:open|closed)\b|"#
        + #"\bapps (?:now |still )?(?:open|closed)\b|"#
        + #"\bopens? (?:your |the )?apps?\b(?! without)"#,
      "locked or unlocked"),
    // A name starts with a capital: "Loop is open".
    Rule(
      .word(say: "locked or unlocked"),
      #"^(?!(?:It|This|That) )[A-Z]\w+ is (?:now |still )?(?:open|closed)\b"#, anyCase: false),
    banned(#"\bestimates?d?\b"#, "lock time"),
    banned(#"\byour hour\b|\btime for yourself\b"#, "free time"),
    banned(#"\bnight screen\b"#, "Can’t sleep?"),
    banned(#"\btalk to someone\b"#, "Call or text for help"),
    banned(#"\bquiet mode\b"#, "what stops"),
    banned(#"\bmute[ds]?\b|\bghost(?:s|ed)?\b"#, "go quiet"),
    banned(#"\b(?:a|your|new|send) messages?\b"#, "a note"),
    banned(#"\bconnect (?:with|to)\b"#, "hang a window"),
    banned(#"\bsunday (?:visit|check-?in)\b"#, "weekly review"),
    banned(#"\bwon’t help you\b"#, "what still works, with “can’t yet”"),
    banned(#"^(?:results|the test)\b(?! on)"#, "the test’s name"),
    banned(#"\bthat’s your\b|\bone more what\b|\beverybody\b"#, "the fact"),
    banned(#"\bnudge\b|\bpoke\b"#, "a note"),
    banned(#"\bhunch\b|\bexperiment\b"#, "10-day test"),
    banned(#"\badd a friend\b"#, "hang a window"),
    banned(#"\bnight off\b|\bstaying up late\b"#, "skip tonight"),
  ]

  /// The rules that name the app.
  static func about(_ name: String) -> [Rule] {
    let name = NSRegularExpression.escapedPattern(for: name)
    return [banned(#"\bturn (?:off "# + name + "|" + name + #" off)\b"#, "pause")]
  }

  private static func banned(_ pattern: String, _ say: String) -> Rule {
    Rule(.word(say: say), pattern)
  }
}
