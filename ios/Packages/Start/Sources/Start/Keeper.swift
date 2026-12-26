import Foundation
import Promises

/// One part of the app behind its pages. The host asks each in turn, so a feature reaches the app by
/// adding its own part and nothing else.
@MainActor public protocol HostedPart: AnyObject {
  /// Puts what it holds into what the pages are shown.
  func fill(_ snapshot: inout Snapshot)
  /// Every command is offered, the lock's and the plan's too, so a part may note what passes. Nil
  /// leaves it to the next part, and then to the host.
  func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer?
  /// Nil when the question isn't this part's.
  func ask(_ question: SystemQuestion) async -> Bool?
  /// "Delete everything". The files go by the list; this is what's held in memory. The files wait for
  /// it, though not for long.
  func forget() async
  /// Comes back once nothing it began is still at work. The app may be put to sleep after this.
  func settled() async
  /// It changed by itself, so the pages are read again.
  var changed: () -> Void { get set }
}

public enum PartAnswer: Sendable, Equatable {
  case done
  case refused(LockAnswer.Refusal)
  /// They've read how deleting everything ended, so it isn't told again.
  case deletionRead
}

extension HostedPart {
  public func ask(_ question: SystemQuestion) async -> Bool? { nil }
  public func settled() async {}
}

/// A part that has something for the friends' part to send, and keeps it until that's taken.
@MainActor public protocol GivingPart: HostedPart {
  /// `send` answers false while it can't be done, and the part asks again the next time.
  func give(through send: @escaping (AppCommand) async -> Bool) async
}

/// A part that keeps something for one feature's own pages, and takes that feature's commands.
@MainActor public protocol Keeper: HostedPart {
  /// The name its commands are sent under.
  var part: String { get }
  func carryOut(_ command: OwnCommand)
  func write(into own: inout OwnState)
}

extension Keeper {
  public func fill(_ snapshot: inout Snapshot) { write(into: &snapshot.own) }

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    guard case .own(let asked) = command, asked.part == part else { return nil }
    carryOut(asked)
    return .done
  }
}

extension SystemQuestion {
  /// What the app can put to iPhone today.
  public static let answered: Set<SystemQuestion> = [
    .notifications, .alarms, .systemSettings, .chooseContact, .widgetGallery,
  ]
}
