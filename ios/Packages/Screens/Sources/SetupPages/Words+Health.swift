import Promises
import Words

/// The sentences about health, each once and exactly as it was given.
extension SetupWords {
  var howOften: Phrase { "How often do you have trouble sleeping?".phrase }
  var oftenForMonths: Phrase { "3 or more nights a week, for months".phrase }
  var lessThanThat: Phrase { "Less than that".phrase }
  var notSure: Phrase { "I’m not sure".phrase }

  var notATreatment: Phrase { "\(name) doesn’t treat insomnia.".phrase }
  var stillLocks: Phrase {
    "It can still lock your apps at night, and leave your sleep alone.".phrase
  }
  var talkToADoctor: Phrase {
    "If trouble sleeping keeps coming back, talk to a doctor.\nAsk about CBT-I.".phrase
  }
  var continueSetup: Phrase { "Continue setup".phrase }
  var whatIsCBTI: Phrase { "What is CBT-I?".phrase }

  var aCourse: Phrase { "CBT-I is a course that treats insomnia.".phrase }
  var whatTheCourseIs: Phrase {
    ("It changes when you go to bed and what you do when you can’t sleep. "
      + "A trained person or an online program guides you.").phrase
  }
  var howToFindIt: Phrase { "How to find it".phrase }

  var healthLines: [Line] {
    [howOften, notATreatment, aCourse].map { Line($0, .headline) }
      + [stillLocks, talkToADoctor, whatTheCourseIs].map { Line($0, .text) }
      + [continueSetup, whatIsCBTI, howToFindIt].map { Line($0, .button) }
      + [oftenForMonths, lessThanThat, notSure].map { Line($0, .label) }
  }
}
