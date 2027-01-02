import Pages
import Promises

/// The widget, offered once and never as a step of setup: on the evening after their first with the app.
extension Setup {
  /// What Tonight's line for it says.
  public static var addWidget: Phrase { words.addWidget }

  /// From noon until the lock has been and gone. Opened once, or let go by, it doesn't come back.
  public static func offersWidget(_ now: Snapshot) -> Bool {
    guard now.allowed[.widgetGallery] != true, let kept = now.own[.setup], kept.finished,
      !kept.isHalfway, !kept.openedWidget, let first = kept.firstEvening
    else { return false }
    let second = first.adding(1, in: now.calendar)
    let ahead = Snapshot.tonightsNight(at: now.now, usual: now.usual, calendar: now.calendar)
    return now.night == second && ahead == second
  }

  /// Opens it, and keeps that it was opened.
  public static func openWidgetOffer(_ now: Snapshot) -> [PageStep] {
    guard var kept = now.own[.setup] else { return [.go(.widgetOffer)] }
    kept.openedWidget = true
    return kept.saving + [.go(.widgetOffer)]
  }

  /// Everything is in place and nothing is left to do, which Tonight says until the first lock.
  public static func isJustDone(_ now: Snapshot) -> Bool {
    guard let kept = now.own[.setup], kept.finished, !kept.isHalfway, let first = kept.firstEvening
    else { return false }
    return !(first < now.night)
  }

  /// The evening that's still to come when setup is done, also for someone who does it past midnight.
  static func firstEvening(_ now: Snapshot) -> Night {
    now.clock(now.now).hour < 12 ? now.night.adding(1, in: now.calendar) : now.night
  }
}
