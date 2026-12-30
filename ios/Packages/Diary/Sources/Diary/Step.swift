import Foundation
import Pages
import Promises
import StageRules

/// What iPhone did before the app began its own work.
public enum Starting: Sendable, Equatable {
  /// Milliseconds.
  case took(Int)
  /// It had the app ready before anyone tapped it.
  case wasAhead
  case notKnown

  /// iPhone closes an app that takes 20 seconds to start, so anything longer is a clock that was set.
  private static let most: TimeInterval = 20

  /// `seconds` goes by the clock that people can set. Nil when iPhone doesn't say.
  public init(_ seconds: TimeInterval?, isAhead: Bool) {
    if isAhead {
      self = .wasAhead
    } else if let seconds, (0...Self.most).contains(seconds) {
      self = .took(Int(seconds * 1000))
    } else {
      self = .notKnown
    }
  }
}

/// What's noted. Each says itself in one line, which `Replay` in Start's tests reads back.
public enum Step: Sendable {
  case started
  case cameToFront
  case left
  case stage(StageMoment)
  /// A question iPhone was asked, and whether it said yes. Nil is no answer.
  case iPhone(SystemQuestion, Bool?)
  /// The screen could show nothing new for this many milliseconds.
  case stoodStill(Int)
  /// Milliseconds from where the app began its own work to its first page, and what came before that.
  case firstPage(after: Int, Starting)
  /// Milliseconds one of the app's own steps at an opening took.
  case took(StaticString, Int)

  static let startedWords = "app started"
  static let leftWords = "left the app"
  static let frontWords = "came to the front"

  /// Nil for what isn't worth a line.
  func words(_ names: inout Names) -> String? {
    switch self {
    case .started: Self.startedWords
    case .cameToFront: Self.frontWords
    case .left: Self.leftWords
    case .stage(let moment): Self.words(moment, &names)
    case .stoodStill(let milliseconds): "stood still \(milliseconds) ms"
    case .took(let what, let milliseconds): "\(what) took \(milliseconds) ms"
    case .firstPage(let after, .took(let starting)):
      "first page after \(starting + after) ms, \(starting) of them iPhone starting the app"
    case .firstPage(let after, .wasAhead): "first page after \(after) ms, iPhone had the app ready"
    case .firstPage(let after, .notKnown):
      "first page after \(after) ms, how long iPhone took to start the app is not known"
    case .iPhone(let question, let answer):
      "iPhone asked for \(names.question(question)): \(answer.map { $0 ? "yes" : "no" } ?? "no answer")"
    }
  }

  private static func words(_ moment: StageMoment, _ names: inout Names) -> String? {
    switch moment {
    case .page(let page): "page \(names.page(page))"
    case .input(let input, let page): said(input, on: page, &names)
    case .ignored(let input, let page): said(input, on: page, &names).map { "ignored \($0)" }
    case .wayOut: "way out"
    case .tab(let tab): "tab \(tab.rawValue)"
    }
  }

  /// iPhone's answers and what was heard come with the step that asked, so they've no line here.
  private static func said(_ input: PageInput, on page: PageID, _ names: inout Names) -> String? {
    let control: (what: String, id: String, value: String?)
    switch input {
    case .tap(let id): control = ("tap", id, nil)
    case .toggle(let id, let on): control = ("toggle", id, on ? "on" : "off")
    case .choose(let id, let choice):
      let isPlain = Quiet.plainChoices.contains(id) && Quiet.controls.contains(choice)
      control = ("choose", id, isPlain ? choice : "answered")
    case .step(let id, let by): control = ("step", id, by > 0 ? "up" : "down")
    case .type(let id, _): control = ("type", id, nil)
    case .time(let id, _): control = ("time", id, nil)
    case .day(let id, _): control = ("day", id, nil)
    case .move(let id, let place): control = ("move", id, "to \(place)")
    case .leftAlone, .answered, .choseApps, .failed, .heard: return nil
    }
    let pageName = names.page(page)
    if Quiet.isAnswered(on: page) { return "answered on \(pageName)" }
    let name = names.control(control.id, on: page)
    // On or off is an answer when nobody can tell to what.
    let value = name == control.id ? control.value.map { " \($0)" } ?? "" : ""
    return "\(control.what) \(name)\(value) on \(pageName)"
  }

  /// What a page asked the app for, or nil when the stage does it by itself.
  static func words(_ step: PageStep, _ names: inout Names) -> String? {
    switch step {
    case .send(let command): "send \(names.command(command))"
    case .ask(let question): "ask \(names.question(question))"
    case .chooseApps: "ask \(names.question(.chooseApps))"
    case .call: "call"
    case .text: "text"
    case .openLink: "open a link"
    case .share(let shared): "share \(names.shared(shared))"
    case .listen: "listen"
    case .stopListening: "stop listening"
    case .go, .back, .close, .fade: nil
    }
  }
}
