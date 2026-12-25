import Promises

/// Stands where a page of the app isn't there yet, so that no tap leads nowhere. The app that isn't
/// finished adds it; a store build loads no such app.
public enum NotBuilt: Feature {
  /// The tabs not built yet, and every page another one leads to that nobody has drawn.
  public static let pages: [PageID] =
    [.sleep, .friends, .settings]
    + [
      "daytime-lock-new", "facts-from", "free-time", "help-with-sleep", "how-sleep-works",
      "notifications", "only-at-home", "other-ways", "shifts", "something-changed", "tasks",
      "tell-us", "why-lastCoffee",
    ].map { PageID($0) }
  public static let developerPart = "developers"

  public struct State: Equatable, Sendable {}

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let tab = Page.Tab(rawValue: id.rawValue)
    return Page(
      id, .list, wayOut: tab == nil ? .back : nil, title: Phrase("Not built yet"),
      main: nil,
      others: id == .settings
        ? [PageButton("developers", Phrase("For developers"), .outline)] : [],
      tab: tab)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    guard input == .tap("developers"),
      let command = try? OwnCommand(developerPart, true)
    else { return [] }
    return [.send(.own(command))]
  }
}
