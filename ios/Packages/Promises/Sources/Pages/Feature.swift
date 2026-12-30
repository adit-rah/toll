import Foundation
import Promises

/// One flow of pages: what they look like, and what each tap does. Pure, so a test can walk through a
/// whole flow at any hour of any night. The app draws the page and carries out the steps.
public protocol Feature: Sendable {
  associatedtype State: Sendable, Equatable
  /// Every page this feature draws. No two features draw the same one.
  static var pages: [PageID] { get }
  static func start(_ page: PageID, _ now: Snapshot) -> State
  static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page
  static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
}

/// What someone did on a page, by the id the page gave that button, row or part.
public enum PageInput: Sendable, Equatable {
  case tap(String)
  case toggle(String, Bool)
  case choose(String, String)
  /// -1 or +1.
  case step(String, Int)
  case type(String, String)
  /// A time picker's wheel came to rest.
  case time(String, TimeOfDay)
  /// A day picker's. Read it with `Snapshot.calendar`.
  case day(String, Date)
  /// A row was dragged to this place, counted from 0.
  case move(String, to: Int)
  /// The page has been on screen and untouched for 30 seconds.
  case leftAlone
  /// iPhone answered something the page asked it.
  case answered(SystemQuestion, Bool)
  /// iPhone couldn't do this: a call, a text or a link the page asked for.
  case failed(PageStep)
  /// What was said while the phone listened, as words. Empty when it couldn't.
  case heard(String)
  /// A daytime lock's apps were chosen and the lock took them: how many.
  case choseApps(UUID, Int)
}

/// What a page asks for after a tap. In order.
public enum PageStep: Sendable, Equatable {
  case send(AppCommand)
  case go(PageID)
  case back
  /// Out of this flow, to where it was opened from.
  case close
  case ask(SystemQuestion)
  /// iPhone's list of apps, for a daytime lock's own. Answered with `.choseApps`.
  case chooseApps(for: UUID)
  case call(String)
  case text(String)
  case openLink(URL)
  case share(Shared)
  /// Fade to black until the next touch.
  case fade
  /// Start and stop turning what's said into words, on the phone. Stopping answers with `.heard`, and
  /// so does starting when it can't.
  case listen
  case stopListening
}
