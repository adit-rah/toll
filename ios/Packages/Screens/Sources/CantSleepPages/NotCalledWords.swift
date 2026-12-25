import Foundation
import Promises
import Words

/// At the largest text the sentence is the number and little else, so that the buttons under it stay
/// in reach.
struct NotCalledWords: WordBook {
  init(name: AppName) {}
  init() {}

  let inPhoneApp = Phrase("Use the Phone app")
  let noNumber = Phrase("No phone number")
  let didntWork = Phrase("That didn’t work")
  let chooseOther = Phrase("Choose another number")

  func title(_ why: NotCalled) -> Phrase {
    switch why {
    case .cantDial: inPhoneApp
    case .noNumber: noNumber
    case .failed: didntWork
    case .notKept: chooseOther
    }
  }

  func sentence(_ why: NotCalled) -> Phrase {
    switch why {
    case .cantDial(let person):
      return Phrase(
        "This page can’t call \(person.number). You can call it there.", large: person.number)
    case .noNumber(let person): return hasNoNumber(person)
    case .notKept(let person): return notKept(person)
    case .failed(.text(let number)): return elsewhere("Text", number)
    case .failed(.openLink(let link)): return elsewhere("Open", link.host() ?? link.absoluteString)
    case .failed(.call(let number)): return elsewhere("Call", number)
    case .failed: return Phrase("Try again, or use another phone.")
    }
  }

  func notKept(_ person: SomeoneToCall) -> Phrase {
    if person.number.isEmpty { return hasNoNumber(person) }
    let change =
      NumberToDial.countryWithExtraZero(person.number).map { "take out the 0 after \($0)" }
      ?? "write only what you’d dial"
    return Phrase(
      "One tap can’t call \(person.number). In Contacts, \(change), then choose them again.")
  }

  private func hasNoNumber(_ person: SomeoneToCall) -> Phrase {
    Phrase(
      "\(HelpWords.cut(person.name, to: 30)) has no phone number in Contacts.",
      spoken: "\(person.name) has no phone number in Contacts.",
      large: "\(HelpWords.cut(person.name, to: 11)) has none")
  }

  private func elsewhere(_ what: String, _ number: String) -> Phrase {
    let shown = HelpNumber.shown(number)
    // Said one digit at a time, never as "nine hundred and eleven".
    let said = number.contains(".") ? number : number.map(String.init).joined(separator: " ")
    return Phrase(
      "\(what) \(shown) from another phone, or try again.",
      spoken: "\(what) \(said) from another phone, or try again.", large: "Another phone: \(shown)")
  }

  var lines: [Line] {
    let someone = SomeoneToCall(
      name: String(repeating: "m", count: 30), number: "+44 (0)20 7946 0958")
    let cases: [NotCalled] = [
      .cantDial(someone), .noNumber(someone), .notKept(someone), .failed(.call("911")),
      .failed(.text("988")), .failed(.back),
    ]
    return cases.flatMap { [Line(title($0), .headline), Line(sentence($0), .text)] }
  }
}
