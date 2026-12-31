import Promises
import Words

/// Every sentence about health on these pages, each once and exactly as it was given.
struct HealthWords: WordBook {
  let name: AppName
  var shared: SharedWords { SharedWords(name: name) }

  // The health check.
  var doAnyApply: Phrase { "Do any of these apply to you?".phrase }
  var canBeRisky: Phrase {
    "Changing sleep habits can be risky with some conditions. Your answer stays on your iPhone."
      .phrase
  }
  func condition(_ one: Health.Condition) -> Phrase {
    switch one {
    case .pregnant: "I’m pregnant".phrase
    case .epilepsy: "I have epilepsy".phrase
    case .bipolar: "I have bipolar disorder".phrase
    case .medicine: "I take medicine that affects sleep".phrase
    }
  }
  var skipTests: Phrase { "Skip, and turn tests off".phrase }
  var testsAreOff: Phrase { "Tests are off.".phrase }
  var askADoctorFirst: Phrase {
    ("Changing sleep habits can be risky with these. Ask a doctor first. "
      + "Everything else in \(name) still works.").phrase
  }
  var changeAnswers: Phrase { "Change my answers".phrase }

  // What happens at night.
  var doAnyHappen: Phrase { "Do any of these happen to you?".phrase }
  var asksOnce: Phrase { "\(name) asks once. Your answers stay on your iPhone.".phrase }
  func sign(_ sign: HealthSign) -> Phrase {
    switch sign {
    case .gasping: "I wake up gasping".phrase
    case .stopsBreathing: "Someone says I stop breathing".phrase
    case .restlessLegs: "My legs feel restless in bed".phrase
    case .sleepyByDay: "I fall asleep during the day".phrase
    case .snores: "I snore loudly".phrase
    }
  }
  /// The row they ticked, quoted as the list has it.
  func chose(_ one: HealthSign) -> Phrase { "You chose “\(sign(one).text)”.".phrase }
  var talkToADoctor: Phrase { "Talk to a doctor about this.".phrase }
  /// What the page says of each row that was ticked. A row without a sentence shows none.
  func said(_ sign: HealthSign) -> Phrase? {
    switch sign {
    case .gasping:
      "You said you wake up gasping. A doctor can find out why. \(name) can’t.".phrase
    case .stopsBreathing, .restlessLegs, .sleepyByDay, .snores: nil
    }
  }
  var dontDrive: Phrase { "If you feel sleepy, don’t drive.".phrase }
  var makeNotes: Phrase { "Make notes for the doctor".phrase }
  var alreadySeen: Phrase { "I’ve already seen a doctor".phrase }

  // Notes for a doctor.
  /// The long word breaks where it should on the smallest iPhone.
  var notesTitle: Phrase {
    Phrase("Notes for your appointment", large: "Notes for your appoint\u{ad}ment")
  }
  var madeWith: Phrase {
    "Made with \(name), a phone app. \(name) can’t diagnose anything.".phrase
  }
  func name(of line: NoteLine) -> Phrase {
    switch line {
    case .fallsAsleep: "Usually falls asleep".phrase
    case .lateUnlocks: "Unlocked apps after \(Format.time(Numbers.lateUnlock))".phrase
    }
  }
  func count(_ some: Int, of all: Int) -> Phrase {
    Phrase("\(some) of \(all)", spoken: Format.count(some, of: all, "nights"))
  }
  var inMyWords: Phrase { "In my words".phrase }
  var turnOnToShare: Phrase { "Turn on what you want to share.".phrase }
  var printOrSend: Phrase { "Print or send".phrase }

  var lines: [Line] {
    let headlines = [doAnyApply, testsAreOff, doAnyHappen, talkToADoctor, notesTitle]
    let text =
      [
        canBeRisky, askADoctorFirst, asksOnce, dontDrive, madeWith, turnOnToShare,
      ] + HealthSign.allCases.compactMap(said)
    let buttons = [skipTests, makeNotes, alreadySeen, printOrSend]
    // A quote of a row is checked as the row is: it says "I" for the person, not for the app.
    let quoted = HealthSign.allCases.map(chose)
    let labels =
      Health.Condition.allCases.map(condition) + HealthSign.allCases.map(sign)
      + NoteLine.allCases.map(name(of:)) + quoted + [changeAnswers, inMyWords, count(9, of: 28)]
    return headlines.map { Line($0, .headline) } + text.map { Line($0, .text) }
      + buttons.map { Line($0, .button) } + labels.map { Line($0, .label) }
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
}
