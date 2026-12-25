import Foundation
import Promises
import Words

/// "Call or text for help": one tap for each way to reach a person.
enum HelpPage {
  static let words = HelpWords()

  static func page(_ now: Snapshot, cantCall: SomeoneToCall? = nil) -> Page {
    let place = HelpPlace(now.calendar.timeZone)
    func button(_ id: String, _ label: Phrase) -> PageButton { PageButton(id, label, .outline) }
    let someone: SomeoneToCall? =
      now.own.callFirst ?? SomeoneToCall(name: "Maximiliana Featherstonehaugh", number: "5550100")
    let emergency = HelpNumber.number(.emergency, in: place) != nil
    let crisis = HelpNumber.number(.crisisCall, in: place) != nil
    let buttons = [
      someone.map { button("person", words.call($0)) },
      emergency ? button("emergency", words.emergency) : nil,
      someone == nil ? button("person", words.someoneIKnow) : nil,
    ]
    let lines =
      crisis
      ? [button("crisis-call", words.crisisCall), button("crisis-text", words.crisisText)]
      : [button("helpline", words.findHelpline)]
    // The largest text puts a lead after the buttons. Where no button says it, the sentence can't wait.
    return Page(
      .help, .list, wayOut: .back, title: CantSleepFlow.shared.callOrTextForHelp,
      lead: emergency ? words.inDanger : nil,
      parts: cantCall.map { [.words(words.dialInPhone($0))] } ?? []
        + (emergency ? [] : [.words(words.inDangerWithNoButton)]),
      others: buttons.compactMap { $0 } + lines, light: .awakeAtNight,
      finePrint: words.noRecord)
  }

  /// Where the first button on that page is chosen, by day. At night it asks for nothing, and leads to
  /// the page itself.
  static func someone(_ now: Snapshot, cantCall: SomeoneToCall? = nil) -> Page {
    let person = now.own.callFirst
    let choose = PageButton(
      "choose", person == nil ? words.chooseContact : words.chooseAnother, .main)
    let help = PageButton("help", CantSleepFlow.shared.callOrTextForHelp, .main)
    let isNight = now.lock.isNight
    return Page(
      .someoneToCall, .list, wayOut: .back, title: words.someoneToCall, lead: words.firstButton,
      parts: (isNight ? nil : cantCall).map { [.words(words.chooseOther($0))] } ?? []
        + (person.map { [.card(Card(title: Phrase($0.name), detail: Phrase($0.number)))] } ?? []),
      main: isNight ? help : choose,
      others: person == nil || isNight ? [] : [PageButton("remove", words.remove)])
  }

  static func tap(
    _ input: PageInput, on page: PageID, _ cantCall: inout SomeoneToCall?, _ now: Snapshot
  ) -> [PageStep] {
    let place = HelpPlace(now.calendar.timeZone)
    func number(_ service: HelpNumber.Service) -> String? { HelpNumber.number(service, in: place) }
    switch input {
    case .tap("emergency"): return number(.emergency).map { opening(now) + [.call($0)] } ?? []
    case .tap("crisis-call"): return number(.crisisCall).map { opening(now) + [.call($0)] } ?? []
    case .tap("crisis-text"): return number(.crisisText).map { opening(now) + [.text($0)] } ?? []
    case .tap("helpline"): return HelpNumber.helplines.map { opening(now) + [.openLink($0)] } ?? []
    case .tap("person"):
      return now.own.callFirst.map { call($0, &cantCall, now) } ?? [.ask(.chooseContact)]
    case .tap("choose"): return [.ask(.chooseContact)]
    case .answered(.chooseContact, true):
      guard let picked = now.own.justPicked else { return [] }
      if page != .someoneToCall { return call(picked, &cantCall, now) }
      // Kept only if one tap will call them at night.
      cantCall = NumberToDial(picked.number) == nil ? picked : nil
      return cantCall == nil ? callFirst(picked) : []
    case .tap("remove"): return callFirst(nil)
    default: return []
    }
  }

  /// A number that can't be understood is shown as it's saved, for the Phone app.
  private static func call(
    _ person: SomeoneToCall, _ cantCall: inout SomeoneToCall?, _ now: Snapshot
  ) -> [PageStep] {
    let number = NumberToDial(person.number)
    cantCall = number == nil ? person : nil
    return opening(now) + (number.map { [.call($0.text)] } ?? [])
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
