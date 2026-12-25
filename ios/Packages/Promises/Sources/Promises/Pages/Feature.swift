import Foundation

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
  /// The page has been on screen and untouched for 30 seconds.
  case leftAlone
  /// iPhone answered something the page asked it.
  case answered(SystemQuestion, Bool)
}

/// What a page asks for after a tap. In order.
public enum PageStep: Sendable, Equatable {
  case send(AppCommand)
  case go(PageID)
  case back
  /// Out of this flow, to where it was opened from.
  case close
  case ask(SystemQuestion)
  case call(String)
  case text(String)
  case openLink(URL)
  /// Fade to black until the next touch.
  case fade
}

/// The questions iPhone asks, and the pages it draws itself.
public enum SystemQuestion: String, Sendable, Equatable, CaseIterable {
  case health, screenTime, notifications, alarms, calendar, location, microphone
  case chooseApps, chooseAlwaysOpen, pay, share, widgetGallery, systemSettings
}
