import Foundation
import Pages
import Promises
import TheDay
import Words

/// The day by the calendar someone picked: a gap worth a few minutes away from the phone, and where the
/// day went.
public enum YourDay: Feature {
  public static let pages: [PageID] = [.freeGap, .gapTimer, .workCalendar, .whereTodayWent]

  public struct State: Sendable, Equatable {
    /// Ticked on the list and not sent yet.
    var ticked: String?
  }

  static let words = DayWords(name: .current)
  static var shared: SharedWords { words.shared }
  static let none = "none"

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if now.lock.isNight { return whileLocked(id, now) }
    let drawn: Page? =
      switch id {
      case .freeGap: gap(now)
      case .gapTimer: timer(now)
      case .workCalendar: which(id, state, now)
      default: nil
      }
    if let drawn { return drawn }
    // Asked once, the first time someone opens where the day went.
    if id == .whereTodayWent, now.own.day != nil, now.own.day?.kept.picked == nil,
      let which = which(id, state, now)
    {
      return which
    }
    return whereItWent(id, now)
  }

  /// A page left open while the lock comes asks nothing more.
  private static func whileLocked(_ id: PageID, _ now: Snapshot) -> Page {
    let until: Date? = if case .locked(let span) = now.lock.outlook { span?.unlock } else { nil }
    return Page(
      id, .view, wayOut: .close,
      title: until.map { shared.appsLockedUntil(now.clock($0)) } ?? shared.tonight,
      lead: until == nil ? nil : shared.callsStillWork,
      others: [PageButton("done", shared.ok, .quiet)])
  }

  // MARK: A gap

  private static func gap(_ now: Snapshot) -> Page? {
    Gap.offered(now).map {
      Page(
        .freeGap, .view, title: words.noEvents(until: now.clock($0.end)), lead: words.takeTen,
        main: PageButton("start", words.startTimer, .main),
        others: [PageButton("not-now", shared.notNow)])
    }
  }

  private static func timer(_ now: Snapshot) -> Page? {
    guard let until = now.own.day?.kept.timer(at: now.now) else { return nil }
    // Without iPhone's yes it can't ring, so it isn't said to.
    let rings = now.allowed[.alarms] == true
    return Page(
      .gapTimer, .view, title: words.putItDown,
      lead: rings ? words.rings(at: now.clock(until)) : words.notLocked,
      others: [PageButton("end", words.endEarly, .quiet)])
  }

  // MARK: Which calendar

  /// Drawn with boxes, though ticking one takes the tick off the other.
  /// Before iPhone has asked, there's no list to show yet. After a no, there's nothing to choose.
  private static func which(_ id: PageID, _ state: State, _ now: Snapshot) -> Page? {
    guard let day = now.own.day, now.allowed[.calendar] != false else { return nil }
    let asked = now.allowed[.calendar] == true
    let ticked = ticked(state, now)
    let choices =
      day.calendars.map { Choice($0.id, Phrase($0.name)) }
      + [Choice(none, shared.noneOfThese)]
    return Page(
      id, .list, wayOut: .close, title: words.whichIsWork, lead: words.countsHours,
      parts: asked
        ? [
          .choices(
            id: "calendar", choices, chosen: ticked.map { [$0] } ?? [], many: true)
        ] : [],
      main: asked
        ? PageButton("picked", shared.done, .main, enabled: ticked != nil)
        : PageButton("ask", shared.continueOn, .main),
      others: [PageButton("no-calendar", shared.notNow)])
  }

  /// What's ticked: the last tap, or the calendar picked before. Empty once they've taken the tick off.
  static func ticked(_ state: State, _ now: Snapshot) -> String? {
    let ticked = state.ticked ?? now.own.day?.work?.id
    return ticked == "" ? nil : ticked
  }

  // MARK: Where it went

  private static func whereItWent(_ id: PageID, _ now: Snapshot) -> Page {
    let went = WhereItWent(now)
    let longest = went.slices.filter { $0.kind == .work }.map(\.minutes).max()
    var named = false
    let slices = went.slices.map { slice in
      // "Work" is written once, in its widest slice.
      let name = !named && slice.kind == .work && slice.minutes == longest
      if name { named = true }
      return DaySlice(slice.kind, minutes: slice.minutes, label: name ? words.work : nil)
    }
    func row(_ kind: DaySlice.Kind, _ name: Phrase) -> Row {
      Row(
        kind.rawValue, name, end: .nothing(words.length(went.minutes(kind))), mark: .slice(kind))
    }
    let rows =
      (went.knowsWork ? [row(.work, words.work)] : [])
      + [row(.free, shared.freeTime), row(.other, words.everythingElse)]
    let bar: [Part] =
      slices.isEmpty
      ? []
      : [
        .dayBar(
          slices, from: words.hour(now.clock(went.from)), to: words.hour(now.clock(went.to)))
      ]
    let mayPick = !went.knowsWork && now.own.day != nil && now.allowed[.calendar] != false
    return Page(
      id, .list, wayOut: .close, title: words.whereItWent,
      parts: bar + [
        .rows(rows), .note(went.knowsWork ? words.fromBoth : words.fromFreeTime),
      ] + (mayPick ? [.rows([Row("which", words.whichIsWork)])] : []),
      main: PageButton("add", words.addFreeTime, .main))
  }
}

extension Snapshot {
  func clock(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }
}
