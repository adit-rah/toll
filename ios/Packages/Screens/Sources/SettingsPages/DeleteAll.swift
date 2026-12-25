import Foundation
import Promises
import Words

/// Deleting everything: asked once, with exactly what goes and what stays, and then how it went. The
/// app's start does the deleting, with or without internet.
public enum DeleteAll: Feature {
  public static let pages: [PageID] = [.deleteEverything, .deleting, .closeFriends]
  public struct State: Equatable, Sendable {}

  static let words = DeleteWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    switch id {
    case .deleting: progress(now)
    case .closeFriends:
      Page(
        .closeFriends, .list, wayOut: .back, title: words.closeQuestion, lead: words.cantUndo,
        parts: [.bullets([words.closeStops, words.closeForgets])],
        main: PageButton("close", words.closeIt, .delete),
        others: [PageButton("cancel", shared.cancel, .outline)])
    default:
      Page(
        .deleteEverything, .list, wayOut: .back, title: words.question, lead: words.cantUndo,
        parts: [
          .heading(words.whatGoes), .bullets(Goes.allCases.map(words.goes)),
          .heading(words.whatStays), .bullets(Stays.allCases.map(words.stays)),
        ],
        main: PageButton("delete", words.delete, .delete),
        others: [PageButton("cancel", shared.cancel, .outline)])
    }
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap("delete"): own(.deleteEverything) + [.go(.deleting)]
    case .tap("cancel"): [.back]
    case .tap("again"): own(.tryDeletingAgain)
    case .tap("close-friends"): [.go(.closeFriends)]
    case .tap("close"): own(.closeFriendsFromHere) + [.go(.deleting)]
    case .tap("set-up"):
      (now.own[.deleting]?.ending.isRead == true ? own(.understood) : []) + [.go(.setup)]
    default: []
    }
  }

  /// Where it stands. With nothing left it's also the first page of an empty app.
  private static func progress(_ now: Snapshot) -> Page {
    let setUp = PageButton("set-up", words.setUpAgain, .main)
    let again = PageButton("again", words.tryAgain, .main)
    guard let deleting = now.own[.deleting] else {
      return Page(.deleting, .list, wayOut: .close, title: words.working, lead: words.appsFirst)
    }
    switch deleting.ending {
    case .done:
      return Page(
        .deleting, .list, title: words.done, lead: words.asNew,
        parts: [.heading(words.whatStays), .bullets(Stays.onThisPhone.map(words.stays))],
        main: setUp)
    case .stillGoing:
      return Page(
        .deleting, .list, title: words.notAll,
        lead: deleting.left == [.box] ? words.boxWaits : words.triesAgain,
        parts: [.heading(words.whatsLeft), .bullets(deleting.left.map(words.left))]
          + (deleting.canStartAgain ? [] : [.note(words.beforeSetup)]),
        main: deleting.canStartAgain ? setUp : again,
        others: deleting.canStartAgain
          ? [PageButton("again", words.tryAgain, .outline)] : [])
    case .heldElsewhere:
      return Page(
        .deleting, .list, title: words.done, lead: words.friendsElsewhere,
        parts: [.words(words.noOtherPhone)], main: setUp,
        others: [PageButton("close-friends", words.closeFromHere, .outline)])
    case .couldntCheck:
      return Page(
        .deleting, .list, title: words.done, lead: words.couldntCheck, main: setUp)
    }
  }
}

extension Deleting.Ending {
  /// Said again at every start until they've read it.
  fileprivate var isRead: Bool { self == .heldElsewhere || self == .couldntCheck }
}

/// What the page says goes. Every saved file is one of these or one of `Stays`, which a test checks.
enum Goes: CaseIterable, Sendable {
  case locks, plan, messages, friends, windows, earlier
}

/// What's still there afterwards, and why.
enum Stays: CaseIterable, Sendable {
  case gifts, otherPhone, purchases, otherApps

  static let onThisPhone: [Stays] = [.gifts, .purchases, .otherApps]
}
