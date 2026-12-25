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
      #"\b(?:at|after|before|by|until)\s+\d{1,2}\b(?!\s*(?:am|pm|:|minute|hour|night|day|h\b|min))"#
    ),
    Rule(.twelveOClock, #"(?<![:\d])12(?::00)?\s*(?:am|pm)\b"#),
    Rule(.rangeWithDash, #"\d(?:\s*[ap]m)?\s*[–-]\s*\d{1,2}(?::\d\d|\s*[ap]m)"#),
    Rule(.lengthWithoutMin, #"\b\d+ h \d\d\b(?! ?min)"#),
    Rule(.countAsWord, #"\b(?:"# + many + #")\s+(?:apps|minutes|hours|nights|days)\b"#),
    Rule(.dayAsOrdinal, #"\bthe \d{1,2}(?:st|nd|rd|th)\b|\b(?:mon|tues|satur|sun)day week\b"#),
    Rule(.testDayAlone, #"^day \d+\.?$"#),
    Rule(
      .nounIs,
      #"\b(?!it\b|that\b|what\b|who\b|there\b|here\b|he\b|she\b|let\b|how\b|when\b|where\b)"#
        + #"\w+’s (?:off|on|up|down|open|locked|asleep|ready|still|not|a|the)\b"#,
      anyCase: false),
    Rule(.punctuation, #"^(?!“).*[!…—]"#),
    Rule(.twoPartHeadline, #"[.?]\s+\S"#, at: [.headline, .notificationTitle]),
    Rule(
      .appSaysI, #"^(?!“).*(?:(?<!CBT-)\bI(?:’ll|’ve|’m|’d)?\b|\b[Mm]y\b|\bme\b)"#,
      anyCase: false, at: appVoice),
    Rule(
      .staleIfLate, #"\bin \d+ (?:minutes?|hours?|min)\b|\b\d+ (?:minutes?|min) (?:left|to go)\b"#,
      at: [.widget]),
    Rule(
      .aboutFriend, #"\b(?:online|active|awake|last seen|seen|asleep|he|she|his|her)\b"#,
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
    banned(#"\bstuff\b|\bthings\b"#, "its name"),
    banned(
      #"\btakes (?:about |only |just )?\d+ (?:seconds?|minutes?)\b|\bit’s easy\b|\bsimply\b"#,
      "what they get, not how quick it is"),
    banned(#"\bstreak\b|\bmissed\b|\bdoor\b"#, "what happened"),
    banned(
      #"\bapps? (?:is|are|stay|will be) (?:still )?open\b|"#
        + #"\bopens? (?:your |the )?apps?\b(?! without)"#,
      "locked or unlocked"),
    banned(#"\bestimates?d?\b"#, "lock time"),
    banned(#"\byour hour\b|\btime for yourself\b"#, "free time"),
    banned(#"\bnight screen\b"#, "Can’t sleep?"),
    banned(#"\btalk to someone\b"#, "Call or text for help"),
    banned(#"\bquiet mode\b"#, "what stops"),
    banned(#"^(?:results|the test)\b(?! on)"#, "the test’s name"),
    banned(#"\bthat’s your\b|\bone more what\b|\bnobody\b|\beverybody\b"#, "the fact"),
    banned(#"\bnudge\b|\bpoke\b"#, "a note"),
    banned(#"\bhunch\b|\bexperiment\b"#, "10-day test"),
    banned(#"\badd a friend\b"#, "hang a window"),
    banned(#"\bnight off\b|\bstaying up late\b"#, "skip tonight"),
  ]

  private static func banned(_ pattern: String, _ say: String) -> Rule {
    Rule(.word(say: say), pattern)
  }
}
