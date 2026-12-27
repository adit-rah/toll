import Promises
import Words

/// Sentences about health that show on two pages, exactly as they were given.
enum Said {
  static let nineHours = "On average it takes about 9 hours to stop cutting into sleep."
  static let smallCup = "A small cup early in the afternoon may not matter."
  static let daylight = "Daylight in the morning is linked with earlier nights."
  static let brightLight = "Bright light in the evening can keep you up."
  static let lowLight = "Low light tells your body it’s night."
  static let earlierNight = "An earlier night can give you more sleep."
  static let nightsPass = "Most bad nights pass."
  static let getUp = "If you’re awake for a while, get up and do something quiet."
  static let askAboutCBT = "Ask about CBT-I."
}

struct StudyWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  let factsFrom = Phrase("Where our facts come from")
  let lead = Phrase("There are two kinds, and each says which it is.")
  let fromYou = Phrase("Your times come from you, your iPhone and Apple Health.")
  let fromStudies = Phrase("What’s true of most people comes from published studies.")
  let sayHowSure = Phrase("Tap a time in your plan to see why it’s there and how sure we are.")
  let tapOne = Phrase("Here’s what we say and what it comes from. Tap one to read it.")
  let inTheMorning = Phrase("The list is here when your apps unlock.")

  func heading(_ topic: Study.Topic) -> Phrase {
    switch topic {
    case .coffee: Phrase("Coffee")
    case .light: Phrase("Light")
    case .sleep: Phrase("Sleep")
    }
  }

  /// Who and how many, so nobody takes a small study for a law.
  func who(_ study: Study.ID) -> Phrase {
    switch study {
    case .nineHours: Phrase("24 studies taken together, 2023")
    case .smallCup: Phrase("One study, 2025. 23 young men")
    case .daylight:
      Phrase("45 studies taken together, 2019. Mostly bright lamps, not daylight")
    case .brightLight: Phrase("One study, 2020. 59 homes")
    case .lowLight: Phrase("Advice from a group of experts, 2022")
    case .earlierNight: Phrase("One sleep lab study, 2023. 144 people aged 10 to 21")
    case .nightsPass:
      Phrase("One study, 2020. 1,248 people aged 35 and over who slept well when it began")
    case .getUp:
      Phrase("11 studies taken together, 2024. Mostly older ones, of people with insomnia")
    case .askAboutCBT: Phrase("A European guideline on insomnia, 2023")
    }
  }

  var lines: [Line] {
    [Line(factsFrom, .headline)]
      + [lead, fromYou, fromStudies, sayHowSure, tapOne, inTheMorning].map { Line($0, .text) }
      + Study.Topic.allCases.map { Line(heading($0), .headline) }
      + Study.ID.allCases.flatMap { [Line(Phrase(Study($0).says), .text), Line(who($0), .label)] }
  }
}
