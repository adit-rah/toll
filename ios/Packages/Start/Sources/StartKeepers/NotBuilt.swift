import Promises
import SettingsPages

/// Stands where a page of the app isn't there yet, so that no tap leads nowhere. The app that isn't
/// finished adds it; a store build loads no such app.
public enum NotBuilt: Feature {
  /// Every page another one leads to that nobody has drawn.
  public static let pages: [PageID] = [
    "daytime-lock-new", "free-time", "friend-settings", "hard-time", "new-baby", "only-at-home",
    "other-ways", "ramadan", "shifts", "something-big", "tasks", "tell-us", "windows",
  ].map { PageID($0) }
  public static let developerPart = "developers"

  public struct State: Equatable, Sendable {}

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    Page(id, .list, wayOut: .back, title: Phrase("Not built yet"), main: nil)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] { [] }
}

extension OwnState {
  /// The last row in Settings, only in an app that isn't finished.
  public mutating func addDeveloperRow() {
    self[.addedRows] = [AddedRow(part: NotBuilt.developerPart, name: "For developers")]
  }
}
