import Foundation

/// Decides what to say. The app and the widget both ask it, so they always say the same thing.
public protocol MessagePart: Sendable {
  /// The one message for this moment, already approved. Nil says nothing, which is often right.
  func message(for snapshot: Snapshot) -> ApprovedMessage?
  /// The one question waiting, one a day at most, never a notification.
  func question(for snapshot: Snapshot) -> ApprovedMessage?
  /// The home screen's card, when no question is waiting.
  func card(for snapshot: Snapshot) -> ApprovedMessage?
  /// That question is on a page in front of someone. Before that it has only been picked.
  func shown(_ id: Message.ID, at now: Date)
  func answered(_ id: Message.ID, _ answer: Answer, at now: Date) async
  /// Every command someone's tap sends, wherever it was. Some of them answer a question, and it
  /// mustn't be asked again that day.
  func heard(_ command: AppCommand, at now: Date) async
  /// What someone turned off, by the names `AppCommand.turn` takes.
  func switchedOff() -> Set<String>
  /// The night it all began, which holds questions back at first. Only the first one told counts.
  func began(on night: Night)

  typealias Answer = MessageAnswer
}

extension MessagePart {
  public func card(for snapshot: Snapshot) -> ApprovedMessage? { nil }
  public func switchedOff() -> Set<String> { [] }
  public func began(on night: Night) {}
  public func shown(_ id: Message.ID, at now: Date) {}

  public func heard(_ command: AppCommand, at now: Date) async {
    if case .answer(let id, let answer) = command { await answered(id, answer, at: now) }
  }
}

public enum MessageAnswer: String, Codable, Sendable {
  case yes, notNow, no, ignored
  /// "Send fewer": this kind comes at most half as often, and said twice it stops. The lock's faults
  /// and the driving warning take no notice.
  case fewer
}

/// The only part that sends a reminder. It counts them, and deletes only what it made.
public protocol Outbox: Sendable {
  func send(_ message: ApprovedMessage, at when: Date, sound: Bool) async -> Sent
  func cancel(_ id: Message.ID) async
  /// Takes back what no longer holds and adds what now does, a week ahead. `appIsOpen` holds back what
  /// someone looking at the app can see for themselves.
  func replan(_ snapshot: Snapshot, appIsOpen: Bool) async
}

extension Outbox {
  public func replan(_ snapshot: Snapshot, appIsOpen: Bool) async {}
}

public enum Sent: String, Codable, Sendable {
  case planned
  /// One a day and one a night from the app, three an evening from friends.
  case overTheLimit
  /// Three went unanswered, so it's quiet for a week.
  case quietWeek
  case notAllowed
}
