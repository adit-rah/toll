import Promises
import Words

extension PageID {
  static let windows = PageID("windows")
  static let windowView = PageID("window-view")
}

/// The windows: see one, and use it. A picture never changes while apps are locked.
public enum WindowFeature: Feature {
  public static let pages: [PageID] = [.windows, .windowView]

  public struct State: Sendable, Equatable {
    /// The one being looked at.
    var window: WindowID?
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if now.lock.isNight { return closed(id) }
    return id == .windowView ? view(state.window ?? now.window, now) : list(now)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    if input == .tap("ok") { return [.close] }
    // A page drawn before the lock may still be tapped.
    guard !now.lock.isNight else { return [] }
    switch input {
    case .choose("free", let id):
      state.window = WindowID(rawValue: id)
      return [.go(.windowView)]
    case .tap("use"):
      return [.send(.window(.use(state.window ?? now.window))), .close]
    default: return []
    }
  }

  private static func closed(_ id: PageID) -> Page {
    let words = WindowWords()
    return Page(
      id, .list, wayOut: .close, title: words.windows, lead: words.inTheMorning,
      main: PageButton("ok", words.shared.ok, .main))
  }

  private static func list(_ now: Snapshot) -> Page {
    let words = WindowWords()
    let choices = WindowID.free.map { id in
      WindowChoice(id, words.name(id), detail: id == now.window ? words.inUse : nil)
    }
    return Page(
      .windows, .list, wayOut: .close, title: words.windows,
      lead: words.changeTheView,
      parts: [.windows(id: "free", choices, chosen: now.window)])
  }

  private static func view(_ id: WindowID, _ now: Snapshot) -> Page {
    let words = WindowWords()
    return Page(
      .windowView, .whole, wayOut: .close, title: words.name(id),
      lead: words.about(id),
      main: id != now.window ? PageButton("use", words.useNow, .main) : nil,
      picture: .window(id, at: TimeOfDay(22)))
  }
}
