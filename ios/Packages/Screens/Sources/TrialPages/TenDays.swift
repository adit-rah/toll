import Foundation
import Promises
import Trials
import Words

/// The tests: choosing a habit, the days themselves, and what came of it. What may be offered, and
/// when, is `Trials`'. A 10-day test from before is still drawn to its end.
public enum TenDays: Feature {
  public static let pages: [PageID] = [
    .tests, .testInvitation, .testChoose, .testMore, .testStart, .testRunning, .testEnded,
    .testReady, .testNights, .testKeep, .testToday,
  ]

  public struct State: Sendable, Equatable {
    /// What the next one would be about.
    var change: Change?
  }

  static let words = TrialWords(name: .current)
  static var shared: SharedWords { words.shared }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if now.lock.isNight { return whileLocked(id, now) }
    guard now.around.health == .clear else { return off(id, now) }
    // A page left open while things changed becomes the list, which is always true.
    return drawn(id, state, Now(now)) ?? shelf(id, Now(now))
  }

  private static func drawn(_ id: PageID, _ state: State, _ now: Now) -> Page? {
    switch id {
    case .testInvitation: now.mayStart ? invitation : nil
    case .testChoose: now.mayStart ? choose(Habit.first, id, now) : nil
    case .testMore: now.mayStart ? choose(Habit.more, id, now) : nil
    case .testStart: now.mayStart ? begin(now.change(state)) : nil
    case .testRunning: running(now)
    case .testEnded: ended(now)
    case .testReady: ready(now)
    case .testNights: nights(now)
    case .testKeep: keep(now)
    case .testToday: today(now)
    default: nil
    }
  }

  /// A page left open while the lock comes asks nothing more.
  private static func whileLocked(_ id: PageID, _ now: Snapshot) -> Page {
    let until: Date? = if case .locked(let span) = now.lock.outlook { span?.unlock } else { nil }
    let title = until.map {
      let time = now.calendar.dateComponents([.hour, .minute], from: $0)
      return shared.appsLockedUntil(TimeOfDay(time.hour ?? 0, time.minute ?? 0))
    }
    return Page(
      id, .above, wayOut: .close, title: title ?? shared.tonight,
      lead: title == nil ? nil : shared.callsStillWork, main: PageButton("done", shared.ok, .main))
  }

  /// After any answer to the health question but a clear one, and before there is one. An answer that
  /// can't be read isn't a reason to ask again.
  private static func off(_ id: PageID, _ now: Snapshot) -> Page {
    if now.planState == .reading || now.planState == .unreadable {
      return Page(
        id, .list, wayOut: .close, title: shared.yourPlan,
        lead: now.planState == .unreadable ? shared.planCantBeRead : nil)
    }
    return Page(
      id, .above, wayOut: .close, title: words.testsAreOff,
      main: PageButton("done", shared.ok, .main),
      others: [PageButton("health", words.changeAnswers)])
  }
}

/// The tests as they stand at one moment.
struct Now {
  let around: Around
  let trials: Trials
  let coffee: TimeOfDay?
  let snapshot: Snapshot

  init(_ snapshot: Snapshot) {
    self.snapshot = snapshot
    around = snapshot.around
    trials = snapshot.own.trials ?? Trials()
    coffee = snapshot.plan?.line(.lastCoffee)?.time
  }

  var stage: Trials.Stage? { trials.latest(around) }
  var newest: Trial? { trials.all.last }
  /// Nothing starts before what's kept has been read: it might already be on.
  var mayStart: Bool {
    snapshot.own.trials != nil && around.mayTest && trials.running(around) == nil
  }
  var results: Results? {
    guard stage == .ready, let newest else { return nil }
    return Results(newest, in: around.calendar)
  }

  var picking: Picking {
    Picking(
      lock: around.lock, coffee: coffee, drinksCoffeeLate: coffee != nil, tried: trials.tried)
  }

  /// The one just chosen, or the last one again.
  func change(_ state: TenDays.State) -> Change {
    state.change ?? newest?.pair.first ?? picking.pair(with: nil).first
  }

  /// "Saturday, January 9", the whole of it even when it's near.
  var resultsDay: String? { trials.resultsDay(around).map(spelled) }

  func spelled(_ night: Night) -> String {
    let calendar = around.calendar
    guard let noon = night.date(at: TimeOfDay(12, 0), in: calendar) else { return "" }
    return "\(Format.weekday(noon, in: calendar)), \(Format.monthDay(noon, in: calendar))"
  }
}

extension Snapshot {
  var around: Around { Around(self) }
}
