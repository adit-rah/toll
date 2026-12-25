import Promises
import Words

struct CantSleepWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  let getUp = Phrase(
    "Get up for a while. Go back to bed when you’re sleepy.", large: "Get up for a while.")
  let whatToDo = Phrase("What to do when I’m up")
  let play = Phrase("Play something to listen to", large: "Play something")

  let sitSomewhere = Phrase("Sit somewhere dim.")
  let readOrRest = Phrase("Read or do something quiet. Go back to bed when you feel sleepy.")
  let makeBlack = Phrase("Make the screen black")

  let picture = Phrase("Picture each thing you hear.")
  let faceDown = Phrase("Put your phone face down. This stops after 10 minutes.")
  let stop = Phrase("Stop")

  let whatToName = Phrase("What should the voice name?")
  let oneAtATime = Phrase("For nights when you can’t sleep. One ordinary thing at a time.")

  func name(of topic: VoiceTopic) -> Phrase {
    switch topic {
    case .house: Phrase("Things around the house")
    case .food: Phrase("Food")
    case .gardens: Phrase("Gardens")
    case .trains: Phrase("Trains and stations")
    case .seaside: Phrase("The seaside")
    case .mix: Phrase("A mix")
    }
  }

  var lines: [Line] {
    [picture, sitSomewhere, whatToName].map { Line($0, .headline) }
      + [getUp, readOrRest, faceDown, oneAtATime].map { Line($0, .text) }
      + [whatToDo, play, makeBlack, stop].map { Line($0, .button) }
      + VoiceTopic.allCases.map { Line(name(of: $0), .label) }
  }
}

struct HelpWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  /// Over a button that calls them.
  let inDanger = Phrase("If you’re in danger, call emergency services.")
  /// Where the page has no such button.
  let inDangerWithNoButton = Phrase("If you’re in danger, call emergency services.")
  let emergency = Phrase("Call emergency services")
  let someoneIKnow = Phrase("Call someone I know")
  let crisisCall = Phrase("Call 9-8-8", spoken: "Call 9 8 8")
  let crisisText = Phrase("Text 9-8-8", spoken: "Text 9 8 8")
  let findHelpline = Phrase("Find a helpline")
  var noRecord: Phrase {
    Phrase("\(name) keeps no record of this screen. Your iPhone still lists calls and texts.")
  }

  func dialInPhone(_ person: SomeoneToCall) -> Phrase {
    Phrase("This page can’t call \(person.number). You can call it in the Phone app.")
  }

  let someoneToCall = Phrase("Someone to call at night")
  let firstButton = Phrase("Their name will be the first button on “Call or text for help”.")
  let chooseContact = Phrase("Choose a contact")
  let chooseAnother = Phrase("Choose someone else")
  let remove = Phrase("Remove")
  func chooseOther(_ person: SomeoneToCall) -> Phrase {
    Phrase("One tap can’t call \(person.number). Choose someone with another number.")
  }

  /// A name too long for the button is cut. At the largest text it keeps to one line, so the next
  /// button stays in sight. VoiceOver says it all.
  func call(_ person: SomeoneToCall) -> Phrase {
    let name = person.name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    if name.isEmpty { return someoneIKnow }
    func cut(to longest: Int) -> String {
      if name.count <= longest { return name }
      let start = name.prefix(longest - 1)
      return (start.last == " " ? start.dropLast() : start) + "…"
    }
    return Phrase(
      "Call \(cut(to: 30))", spoken: "Call \(name)", large: "Call \(cut(to: 12))")
  }

  var lines: [Line] {
    let longest = SomeoneToCall(name: String(repeating: "m", count: 30), number: "1")
    return [Line(someoneToCall, .headline)]
      + [
        inDanger, inDangerWithNoButton, noRecord, firstButton, dialInPhone(longest),
        chooseOther(longest),
      ]
      .map { Line($0, .text) }
      + [
        emergency, someoneIKnow, crisisCall, crisisText, findHelpline, chooseContact,
        chooseAnother, remove, call(longest),
      ].map { Line($0, .button) }
  }
}
