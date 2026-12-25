import Promises
import SettingsPages

/// Stands where a page of the app isn't there yet, so that no tap leads nowhere. The app that isn't
/// finished adds it; a store build loads no such app.
public enum NotBuilt: Feature {
  /// The tabs not built yet, and every page another one leads to that nobody has drawn.
  public static let pages: [PageID] =
    [.sleep, .friends]
    + [
      "daytime-lock-new", "free-time", "friend-settings", "hard-time", "health-check",
      "just-the-lock", "new-baby", "only-at-home", "other-ways", "ramadan", "setup-times", "shifts",
      "something-big", "tasks", "tell-us", "voice-names", "why-lastCoffee", "windows", "your-plan",
    ].map { PageID($0) }
  public static let developerPart = "developers"

  public struct State: Equatable, Sendable {}

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let tab = Page.Tab(rawValue: id.rawValue)
    return Page(
      id, .list, wayOut: tab == nil ? .back : nil, title: Phrase("Not built yet"), main: nil,
      tab: tab)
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
