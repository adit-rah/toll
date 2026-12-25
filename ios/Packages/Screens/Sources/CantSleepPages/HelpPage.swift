import Foundation
import Promises
import Words

/// "Call or text for help": one tap for each way to reach a person.
enum HelpPage {
  static let words = HelpWords()

  static func page(_ now: Snapshot) -> Page {
    let hasButton = callsEmergencyServices(now)
    let lines = lines(now)
    // The person they chose is first. Anyone else comes after emergency services.
    let place = now.own.callFirst == nil && hasButton ? 1 : 0
    // The largest text puts a lead after the buttons. Where no button says it, the sentence can't wait.
    return Page(
      .help, .list, wayOut: .back, title: CantSleepFlow.shared.callOrTextForHelp,
      lead: hasButton ? words.inDanger : nil,
      parts: hasButton ? [] : [.words(words.inDangerWithNoButton)],
      others: lines.prefix(place) + [person(now)] + lines.dropFirst(place), light: .awakeAtNight,
      finePrint: words.noRecord)
  }

  static func callsEmergencyServices(_ now: Snapshot) -> Bool {
    HelpNumber.number(.emergency, in: HelpPlace(now.calendar.timeZone)) != nil
  }

  static func person(_ now: Snapshot) -> PageButton {
    PageButton("person", now.own.callFirst.map(words.call) ?? words.someoneIKnow, .outline)
  }

  /// Emergency services and the crisis lines, wherever they have a number.
  static func lines(_ now: Snapshot) -> [PageButton] {
    let place = HelpPlace(now.calendar.timeZone)
    func button(_ id: String, _ label: Phrase) -> PageButton { PageButton(id, label, .outline) }
    let emergency = callsEmergencyServices(now) ? [button("emergency", words.emergency)] : []
    return emergency
      + (HelpNumber.number(.crisisCall, in: place) != nil
        ? [button("crisis-call", words.crisisCall), button("crisis-text", words.crisisText)]
        : [button("helpline", words.findHelpline)])
  }

  /// Where the first button on that page is chosen, by day. At night it asks for nothing, and leads to
  /// the page itself.
  static func someone(_ now: Snapshot) -> Page {
    let person = now.own.callFirst
    let choose = PageButton(
      "choose", person == nil ? words.chooseContact : words.chooseAnother, .main)
    let help = PageButton("help", CantSleepFlow.shared.callOrTextForHelp, .main)
    let isNight = now.lock.isNight
    return Page(
      .someoneToCall, .list, wayOut: .back, title: words.someoneToCall, lead: words.firstButton,
      parts: person.map {
        [.card(Card(title: Phrase($0.name), detail: Phrase($0.number)))]
      } ?? [],
      main: isNight ? help : choose,
      others: person == nil || isNight ? [] : [PageButton("remove", words.remove)])
  }

  static func tap(
    _ input: PageInput, on page: PageID, _ notCalled: inout NotCalled?, _ now: Snapshot
  ) -> [PageStep] {
    let place = HelpPlace(now.calendar.timeZone)
    func number(_ service: HelpNumber.Service) -> String? { HelpNumber.number(service, in: place) }
    switch input {
    case .tap("emergency"): return number(.emergency).map { opening(now) + [.call($0)] } ?? []
    case .tap("crisis-call"): return number(.crisisCall).map { opening(now) + [.call($0)] } ?? []
    case .tap("crisis-text"): return number(.crisisText).map { opening(now) + [.text($0)] } ?? []
    case .tap("helpline"): return HelpNumber.helplines.map { opening(now) + [.openLink($0)] } ?? []
    case .tap("person"):
      return now.own.callFirst.map { call($0, on: page, &notCalled, now) } ?? [.ask(.chooseContact)]
    case .tap("choose"): return [.ask(.chooseContact)]
    case .answered(.chooseContact, true):
      // Read as it is, so that someone with no number isn't taken for nobody.
      guard let picked = now.own[.justPicked] else { return [] }
      if case .notKept = notCalled, page == .notCalled { return keep(picked, on: page, &notCalled) }
      return page == .someoneToCall
        ? keep(picked, on: page, &notCalled) : call(picked, on: page, &notCalled, now)
    case .failed(let step): return tell(.failed(step), on: page, &notCalled)
    case .tap("remove"): return callFirst(nil)
    default: return []
    }
  }

  /// A number that can't be understood is shown as it's saved, for the Phone app.
  private static func call(
    _ person: SomeoneToCall, on page: PageID, _ notCalled: inout NotCalled?, _ now: Snapshot
  ) -> [PageStep] {
    if person.number.isEmpty { return tell(.noNumber(person), on: page, &notCalled) }
    guard let number = NumberToDial(person.number) else {
      return opening(now) + tell(.cantDial(person), on: page, &notCalled)
    }
    return opening(now) + [.call(number.text)]
  }

  private static func keep(
    _ person: SomeoneToCall, on page: PageID, _ notCalled: inout NotCalled?
  ) -> [PageStep] {
    guard NumberToDial(person.number) != nil else {
      return tell(.notKept(person), on: page, &notCalled)
    }
    return callFirst(person) + (page == .notCalled ? [.back] : [])
  }

  private static func tell(
    _ why: NotCalled, on page: PageID, _ notCalled: inout NotCalled?
  ) -> [PageStep] {
    notCalled = why
    return page == .notCalled ? [] : [.go(.notCalled)]
  }

  private static func callFirst(_ person: SomeoneToCall?) -> [PageStep] {
    CantSleepFlow.own(HelpCommand.part, HelpCommand.callFirst(person))
  }

  /// The app that calls, texts or shows the page may itself be shut. Nobody can be sure that iPhone
  /// always leaves the Phone app open, so apps are opened for a call as well. An unlock that's open now
  /// may end before they've finished, so it's asked for again. None of it can stop the call.
  private static func opening(_ now: Snapshot) -> [PageStep] {
    let mayBeShut: Bool =
      switch now.lock.state {
      case .locked, .waiting, .due, .overdue, .unlocked, .broken: true
      case .notSetUp, .open, .skipped, .paused, .away: false
      }
    return mayBeShut || !now.lock.daytime.isEmpty ? [.send(.lock(.unlock(.urgent)))] : []
  }
}
