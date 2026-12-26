import Foundation
import Promises
import StageRules

/// One line of the diary: when, and what, in words made from names in the code.
struct Line: Sendable, Equatable {
  let at: Date
  var words: String
}

/// What's noted. Each says itself in one line, which `Replay` in Start's tests reads back.
public enum Step: Sendable {
  case started
  case cameToFront
  case left
  case stage(StageMoment)
  /// A question iPhone was asked, and whether it said yes. Nil is no answer.
  case iPhone(SystemQuestion, Bool?)

  /// Nil for what isn't worth a line.
  var words: String? {
    switch self {
    case .started: "app started"
    case .cameToFront: "came to the front"
    case .left: "left the app"
    case .stage(let moment): Self.words(moment)
    case .iPhone(let question, let answer):
      "iPhone asked for \(question.rawValue): \(answer.map { $0 ? "yes" : "no" } ?? "no answer")"
    }
  }

  private static func words(_ moment: StageMoment) -> String? {
    switch moment {
    case .page(let page): "page \(Quiet.page(page))"
    case .input(let input, let page):
      said(input, on: page).map { "\($0) on \(Quiet.page(page))" }
    case .ignored(let input, let page):
      said(input, on: page).map { "ignored \($0) on \(Quiet.page(page))" }
    case .wayOut: "way out"
    case .tab(let tab): "tab \(tab.rawValue)"
    }
  }

  /// iPhone's answers and what was heard come with the step that asked, so they've no line here.
  private static func said(_ input: PageInput, on page: PageID) -> String? {
    if case .leftAlone = input { return nil }
    let control: (what: String, id: String, value: String?)
    switch input {
    case .tap(let id): control = ("tap", id, nil)
    case .toggle(let id, let on): control = ("toggle", id, on ? "on" : "off")
    case .choose(let id, let choice):
      control = ("choose", id, Quiet.plainChoices.contains(id) ? Quiet.name(choice) : "answered")
    case .step(let id, let by): control = ("step", id, by > 0 ? "up" : "down")
    case .type(let id, _): control = ("type", id, nil)
    case .time(let id, _): control = ("time", id, nil)
    case .day(let id, _): control = ("day", id, nil)
    case .move(let id, let place): control = ("move", id, "to \(place)")
    case .leftAlone, .answered, .failed, .heard: return nil
    }
    if Quiet.isAnswered(on: page) { return "answered" }
    return ([control.what, Quiet.name(control.id)] + [control.value].compactMap { $0 })
      .joined(separator: " ")
  }

  /// What a page asked the app for, or nil when the stage does it by itself.
  static func words(_ step: PageStep) -> String? {
    switch step {
    case .send(let command): "send \(Quiet.name(command))"
    case .ask(let question): "ask \(question.rawValue)"
    case .call: "call"
    case .text: "text"
    case .openLink: "open a link"
    case .share(let shared): "share \(Quiet.caseName(shared))"
    case .listen: "listen"
    case .stopListening: "stop listening"
    case .go, .back, .close, .fade: nil
    }
  }
}
