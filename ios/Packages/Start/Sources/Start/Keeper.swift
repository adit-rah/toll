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
  /// True while nothing is to be said yet, such as before setup is finished.
  func holdsBackMessages(_ snapshot: Snapshot) -> Bool
}

/// A part that needs more than a page is given, such as one that writes a file for the Home Screen's
/// widget. It's shown how things stand whenever they're read, so it writes only what changed.
public protocol WatchingPart: HostedPart {
  func look(_ started: Started, _ snapshot: Snapshot)
}

/// A part that needs the parts themselves as well as what the pages are shown: it's told whenever
/// they're read, and after a command from outside the pages.
@MainActor public protocol WatchingPart: HostedPart {
  func look(_ started: Started, _ snapshot: Snapshot)
}

public enum PartAnswer: Sendable, Equatable {
  case done
  case refused(LockAnswer.Refusal)
  /// They've read how deleting everything ended, so it isn't told again.
  case deletionRead
}

extension HostedPart {
  public func holdsBackMessages(_ snapshot: Snapshot) -> Bool { false }

  public func ask(_ question: SystemQuestion) async -> Bool? { nil }
  public func settled() async {}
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
