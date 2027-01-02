import Foundation
import Pages
import Promises
import Words

extension Setup {
  static func window(_ state: State, _ now: Snapshot) -> WindowID {
    state.window ?? (WindowID.free.contains(now.window) ? now.window : .rooftops)
  }

  /// Not a step: nobody opens the app for a view. Tonight offers it once the plan is made.
  static func firstWindow(_ state: State, _ now: Snapshot) -> Page {
    let chosen = window(state, now)
    return Page(
      .firstWindow, .view, wayOut: .back, title: words.chooseWindow,
      lead: words.viewBehind,
      parts: [
        .windows(
          id: "window",
          WindowID.free.compactMap { id in shared.windowName(id).map { WindowChoice(id, $0) } },
          chosen: chosen, showing: .grid)
      ],
      main: PageButton("hang", words.use(shared.windowName(chosen) ?? shared.rooftops), .main))
  }

  /// Offered once they've had an evening with the app.
  static var widgetOffer: Page {
    Page(
      .widgetOffer, .view, wayOut: .close, title: words.addToHomeScreen,
      lead: words.seeAndLock, main: PageButton("show-widget", words.showMeHow, .main),
      others: [PageButton("skip-widget", words.skipForNow, .quiet)])
  }

  static func widgetSteps(_ now: Snapshot) -> Page {
    var parts: [Part] = [.steps([words.touchAndHold, words.tapEdit, words.searchForIt])]
    if case .locks(let span?) = now.lock.outlook {
      let shown = Message(
        id: "setup-widget", rank: .plan, title: shared.appsLockAt,
        detail: Phrase(Format.time(now.clock(span.lock))),
        shows: DateInterval(start: now.now, duration: 60))
      parts.append(.widget(shown, wide: true))
    }
    return Page(
      .widgetSteps, .list, wayOut: .back, title: words.addTheWidget,
      lead: words.wheneverYouLook, parts: parts, main: PageButton("home", shared.done, .main))
  }
}
