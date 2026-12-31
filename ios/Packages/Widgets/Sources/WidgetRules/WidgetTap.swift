import Foundation
import Promises

/// What a button on a widget may send. It's a list of its own, so that no message can put anything
/// that unlocks on the Home Screen.
public enum WidgetTap: Sendable, Equatable {
  case lockNow
  /// Takes back a lock made by hand a moment ago.
  case undo
  case turnOn
  case imOutside
  case notTonight(message: String)
  case answer(offer: UUID, yes: Bool)
  /// How last night was. After a bad one the app opens at the plan for today.
  case sleptWell, sleptBadly
  /// Opens the app at a page. Nothing is sent from the widget.
  case open(String)

  /// Nil for anything a widget mustn't send.
  public init?(_ command: AppCommand) {
    switch command {
    case .lock(.lockNow): self = .lockNow
    case .lock(.undo): self = .undo
    case .lock(.resume): self = .turnOn
    case .evening(.iWentOutside): self = .imOutside
    case .answer(let message, .notNow): self = .notTonight(message: message)
    case .answer(WidgetRule.asksSleep, .yes): self = .sleptWell
    case .plan(.answer(let offer, let yes)): self = .answer(offer: offer, yes: yes)
    case .open(let page): self = .open(page.rawValue)
    default: return nil
    }
  }

  /// It takes back, skips or unlocks, so it's never drawn as the button that goes on.
  var leavesOff: Bool {
    switch self {
    case .undo, .notTonight: true
    case .lockNow, .turnOn, .imOutside, .answer, .sleptWell, .sleptBadly, .open: false
    }
  }

  /// The same command the app's own button sends, said to come from a widget.
  public var command: AppCommand {
    switch self {
    case .lockNow: .lock(.lockNow(from: .widget))
    case .undo: .lock(.undo(from: .widget))
    case .turnOn: .lock(.resume)
    case .imOutside: .evening(.iWentOutside)
    case .notTonight(let message): .answer(message: message, .notNow)
    case .answer(let offer, let yes): .plan(.answer(offer, yes: yes))
    case .open(let page): .open(PageID(page))
    case .sleptWell, .sleptBadly: .answer(message: WidgetRule.asksSleep, .yes)
    }
  }

  /// The page to show once the command is carried out.
  public var thenOpens: PageID? {
    self == .sleptBadly ? PageID("plan-for-today") : nil
  }

  /// How a button carries it to the program that does it.
  public var text: String {
    switch self {
    case .lockNow: "lockNow"
    case .undo: "undo"
    case .turnOn: "turnOn"
    case .imOutside: "imOutside"
    case .notTonight(let message): "notTonight:\(message)"
    case .answer(let offer, let yes): "\(yes ? "yes" : "no"):\(offer.uuidString)"
    case .open(let page): "open:\(page)"
    case .sleptWell: "sleptWell"
    case .sleptBadly: "sleptBadly"
    }
  }

  public init?(text: String) {
    let parts = text.split(separator: ":", maxSplits: 1).map(String.init)
    switch (parts.first, parts.count > 1 ? parts[1] : nil) {
    case ("lockNow", nil): self = .lockNow
    case ("undo", nil): self = .undo
    case ("turnOn", nil): self = .turnOn
    case ("imOutside", nil): self = .imOutside
    case ("sleptWell", nil): self = .sleptWell
    case ("sleptBadly", nil): self = .sleptBadly
    case ("notTonight", let message?): self = .notTonight(message: message)
    case ("yes", let id?), ("no", let id?):
      guard let offer = UUID(uuidString: id) else { return nil }
      self = .answer(offer: offer, yes: parts[0] == "yes")
    case ("open", let page?): self = .open(page)
    default: return nil
    }
  }
}
