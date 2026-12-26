import Foundation
import Promises
import Words

extension Setup {
  /// The windows that are free on every phone.
  public static let free: [WindowID] = [.rooftops, .openSea, .plainSky]

  static func window(_ state: State, _ now: Snapshot) -> WindowID {
    state.window ?? (free.contains(now.window) ? now.window : .rooftops)
  }

  static func firstWindow(_ state: State, _ now: Snapshot) -> Page {
    let chosen = window(state, now)
    return Page(
      .firstWindow, .list, wayOut: .back, step: step(7), title: words.chooseWindow,
      lead: words.viewBehind,
      parts: [
        .windows(
          id: "window",
          free.compactMap { id in shared.windowName(id).map { WindowChoice(id, $0) } },
          chosen: chosen)
      ],
      main: PageButton("hang", words.use(shared.windowName(chosen) ?? shared.rooftops), .main))
  }

  static var widget: Page {
    Page(
      .widget, .above, wayOut: .back, step: step(8), title: words.addToHomeScreen,
      lead: words.whatTheWidgetDoes, main: PageButton("show-me", words.showMeHow, .main),
      others: [PageButton("home", words.skipForNow)])
  }

  static func widgetSteps(_ state: State, _ now: Snapshot) -> Page {
    var parts: [Part] = [.steps([words.touchAndHold, words.tapEdit, words.searchForIt])]
    if case .locks(let span?) = now.lock.outlook {
      let shown = Message(
        id: "setup-widget", rank: .plan, title: shared.appsLockAt,
        detail: Phrase(Format.time(now.clock(span.lock))),
        shows: DateInterval(start: now.now, duration: 60))
      parts.append(.widget(shown, wide: true))
    }
    return Page(
      .widgetSteps, .list, wayOut: .back, step: state.isOnItsOwn ? nil : step(8),
      title: words.addTheWidget,
      lead: words.wheneverYouLook, parts: parts, main: PageButton("home", shared.done, .main))
  }
}
