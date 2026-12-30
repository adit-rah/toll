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
  /// What the plan has to know from this part that nobody tapped, such as a test that ended by itself.
  /// Asked after everything that can change it. A part says each thing once.
  func tellsPlan(_ now: Snapshot) -> [PlanCommand]
  /// Nil when the question isn't this part's.
  func ask(_ question: SystemQuestion) async -> Bool?
  /// Reads what iPhone would take a while to say, away from the thread that draws. At every return to the
  /// front, and before the first page.
  func readAhead() async
  /// The same, for what depends on the day.
  func readAhead(at now: Date, in calendar: Calendar) async
  /// "Delete everything". The files go by the list; this is what's held in memory. The files wait for
  /// it, though not for long.
  func forget() async
  /// Comes back once nothing it began is still at work. The app may be put to sleep after this.
  func settled() async
  /// Its own page, when there's something to say that nobody asked for. Asked as the app comes to the
  /// front.
  func due(in snapshot: Snapshot) -> PageID?
  /// It changed by itself, so the pages are read again.
  var changed: () -> Void { get set }
  /// True while nothing is to be said yet, such as before setup is finished.
  func holdsBackMessages(_ snapshot: Snapshot) -> Bool
  /// The end of tonight's last event and the start of tomorrow's first, from a part that reads a
  /// calendar. Nil while it can't.
  func calendarTimes(_ now: Snapshot) -> (lastEnd: Date?, firstStart: Date?)?
  /// Called when what `tellsPlan` or `calendarTimes` would say has changed outside the app.
  var planShouldHear: () -> Void { get set }
}

/// A part that needs more than a page is given, such as one that writes a file for the Home Screen's
/// widget. It's shown how things stand whenever they're read, so it writes only what changed.
public protocol WatchingPart: HostedPart {
  func look(_ started: Started, _ snapshot: Snapshot)
}

/// A part that puts before the pages what only the plan can word.
public protocol PlanWordsPart: HostedPart {
  func fill(_ snapshot: inout Snapshot, wordedBy plan: any PlanPart)
}

/// A part that makes itself felt when a tap in the app locks apps. Nothing else at night does: not a
/// timer, a widget, Siri or a notification.
public protocol LockFelt: HostedPart {
  func lockedByTap()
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
  public func tellsPlan(_ now: Snapshot) -> [PlanCommand] { [] }
  public func settled() async {}
  public func readAhead() async {}
  public func readAhead(at now: Date, in calendar: Calendar) async { await readAhead() }
  public func due(in snapshot: Snapshot) -> PageID? { nil }
  public func calendarTimes(_ now: Snapshot) -> (lastEnd: Date?, firstStart: Date?)? { nil }
  public var planShouldHear: () -> Void {
    get { {} }
    set {}
  }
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
  /// Other names it takes commands under, for pages that can't share its own.
  var alsoTakes: [String] { get }
  func carryOut(_ command: OwnCommand)
  func write(into own: inout OwnState)
}

extension Keeper {
  public var alsoTakes: [String] { [] }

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
    .notifications, .alarms, .systemSettings, .chooseContact, .widgetGallery, .reminders,
    .microphone, .speech, .calendar,
  ]
}
