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

  let someoneToCall = Phrase("Someone to call at night")
  let firstButton = Phrase("Their name will be the first button on “Call or text for help”.")
  let chooseContact = Phrase("Choose a contact")
  let chooseAnother = Phrase("Choose someone else")
  let remove = Phrase("Remove")

  /// A name too long for the button gives its first word, or else the words without a name. At the
  /// largest text a name keeps to one line, so the next button stays in sight. VoiceOver says it all.
  func call(_ person: SomeoneToCall) -> Phrase {
    let longest = 30
    let oneLine = 12
    let name = person.name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    let short = name.count <= longest ? name : name.split(separator: " ").first.map(String.init)
    guard let short, !short.isEmpty, short.count <= longest else { return someoneIKnow }
    let cut = name.count <= oneLine ? name : name.prefix(oneLine - 1) + "…"
    return Phrase("Call \(short)", spoken: "Call \(name)", large: "Call \(cut)")
  }

  var lines: [Line] {
    let longest = SomeoneToCall(name: String(repeating: "m", count: 30), number: "1")
    return [Line(someoneToCall, .headline)]
      + [inDanger, inDangerWithNoButton, noRecord, firstButton].map { Line($0, .text) }
      + [
        emergency, someoneIKnow, crisisCall, crisisText, findHelpline, chooseContact,
        chooseAnother, remove, call(longest),
      ].map { Line($0, .button) }
  }
}
