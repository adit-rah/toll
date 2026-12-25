import Promises

/// What does or keeps something for one feature's own pages. The start hands it that feature's
/// commands, and shows the pages what it wrote. A page that sends a command nobody here takes, or asks
/// a question nobody answers, fails the tests.
@MainActor public protocol Keeper: AnyObject {
  /// The name its commands are sent under.
  var part: String { get }
  func carryOut(_ command: OwnCommand)
  func write(into own: inout OwnState)
  /// It changed by itself, so the pages are read again.
  var changed: () -> Void { get set }
  /// "Delete everything". The files go by the list; this is what's held in memory.
  func forget()
}

extension SystemQuestion {
  /// What the app can put to iPhone today.
  public static let answered: Set<SystemQuestion> = [
    .notifications, .alarms, .systemSettings, .chooseContact, .calendar,
  ]
}
