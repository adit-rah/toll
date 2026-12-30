import Foundation
import Pages
import Promises
import Words

/// Deleting everything: asked once, with exactly what goes and what stays, and then how it went. The
/// app's start does the deleting, with or without internet.
public enum DeleteAll: Feature {
  public static let pages: [PageID] = [.deleteEverything, .deleting]
  public struct State: Equatable, Sendable {}

  static let words = DeleteWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let reminders = now.allowed[.reminders]
    return switch id {
    case .deleting: progress(now)
    default:
      Page(
        .deleteEverything, .list, wayOut: .back, title: words.question,
        lead: now.lock.isNight ? WorkedOut.words.deleteLater : words.cantUndo,
        parts: [
          .heading(words.whatGoes),
          .bullets(Goes.allCases.map { words.goes($0, reminders: reminders) }),
          .heading(words.whatStays),
          .bullets(Stays.allCases.map { words.stays($0, reminders: reminders) }),
        ],
        main: now.lock.isNight ? nil : PageButton("delete", words.delete, .delete),
        others: now.lock.isNight ? [] : [PageButton("cancel", shared.cancel, .outline)])
    }
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    // A lock may have started while the page was up, and deleting would open it.
    case .tap("delete"): now.lock.isNight ? [] : delete + [.go(.deleting)]
    case .tap("cancel"): [.back]
    case .tap("again") where now.deletion == .notBegun:
      now.lock.isNight ? [] : delete
    case .tap("again"): tryAgain
    case .tap("set-up"):
      (now.deletion?.isRead == true ? own(.understood) : []) + [.go(.setup)]
    case .leftAlone: now.lock.isNight ? [.fade] : []
    default: []
    }
  }

  /// The start takes this one before the lock does, and deletes everything there is.
  private static let delete: [PageStep] = [.send(.lock(.deleteEverything))]

  /// The start reads everything again, and what's left to delete is tried first.
  private static let tryAgain: [PageStep] =
    (try? OwnCommand("app", "tryAgain")).map { [.send(.own($0))] } ?? []

  /// Where it stands. With nothing left it's also the first page of an empty app.
  private static func progress(_ now: Snapshot) -> Page {
    let setUp = PageButton("set-up", words.setUpAgain, .main)
    let again = PageButton("again", words.tryAgain, .main)
    guard let deletion = now.deletion else {
      return Page(.deleting, .list, wayOut: .close, title: words.working, lead: words.appsFirst)
    }
    switch deletion {
    case .notBegun:
      return Page(
        .deleting, .list, wayOut: .close, title: words.nothingDeleted,
        lead: now.lock.isNight ? WorkedOut.words.deleteLater : words.makeRoom,
        main: now.lock.isNight ? nil : again)
    case .done:
      return Page(
        .deleting, .list, title: words.done, lead: words.asNew,
        parts: [
          .heading(words.whatStays),
          .bullets(
            Stays.onThisPhone.map { words.stays($0, reminders: now.allowed[.reminders]) }),
        ],
        main: setUp)
    case .stillGoing:
      // Until it's known what's left, nobody is told that they can start over.
      let deleting = now.own[.deleting] ?? Deleting(left: [], canStartAgain: false)
      return Page(
        .deleting, .list, wayOut: deleting.canStartAgain ? nil : .close, title: words.notAll,
        lead: deleting.left == [.box] ? words.boxWaits : words.triesAgain,
        parts: (deleting.left.isEmpty
          ? [] : [.heading(words.whatsLeft), .bullets(deleting.left.map(words.left))])
          + (deleting.canStartAgain || deleting.left.isEmpty ? [] : [.note(words.beforeSetup)]),
        main: deleting.canStartAgain ? setUp : again,
        others: deleting.canStartAgain
          ? [PageButton("again", words.tryAgain, .outline)] : [])
    case .heldElsewhere:
      return Page(
        .deleting, .list, title: words.done, lead: words.friendsElsewhere,
        parts: [.words(words.noOtherPhone)], main: setUp)
    case .couldntCheck:
      return Page(
        .deleting, .list, title: words.done, lead: words.couldntCheck, main: setUp)
    }
  }
}

extension Deletion {
  /// Said again at every start until they've read it.
  fileprivate var isRead: Bool { self == .heldElsewhere || self == .couldntCheck }
}

/// What the page says goes. Every saved file is one of these or one of `Stays`, which a test checks.
enum Goes: CaseIterable, Sendable {
  case locks, plan, tasks, messages, friends, windows, earlier
}

/// What's still there afterwards, and why.
enum Stays: CaseIterable, Sendable {
  case gifts, otherPhone, purchases, otherApps

  static let onThisPhone: [Stays] = [.gifts, .purchases, .otherApps]
}
