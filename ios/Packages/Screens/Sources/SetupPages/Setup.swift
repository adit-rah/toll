import Foundation
import Promises
import Words

/// The first pages anyone sees: when they sleep, what keeps them up, which apps lock, the plan that
/// follows, a window and the widget. Every step works with nothing allowed and nothing known.
public enum Setup: Feature {
  public static let pages: [PageID] = [
    .setup, .sleepTimes, .keepsUp, .howOften, .notTreated, .aboutCBTI, .intoBed, .foundTimes,
    .typeTimes, .weekendTimes, .lockTimes, .lockDays, .lockDay, .daySleep, .whichApps, .noAccess,
    .firstPlan, .pastLock,
    .firstWindow, .widget, .widgetSteps, .justTheLock,
  ]
  /// Where someone who left comes back to. The pages between them come again, with the same answers
  /// filled in.
  static let landings: [PageID] = [.setup, .sleepTimes, .keepsUp, .whichApps, .firstPlan]

  public struct State: Sendable, Equatable {
    var kept: SetupKept
    /// Said here, or known to the plan already.
    var hasTrouble: Bool
    /// The plan couldn't say when this was made, so it's asked again once it can.
    var isUnheard = false
    /// Times on a page that nobody has agreed to yet.
    var draft: Draft?
    var bed: TimeOfDay?
    var lockDraft: LockTimes?
    var dayDraft: UsualHours?
    /// The evening on the page for one of them, 1 is Sunday.
    var evening = 1
    /// Lines switched off here, so each keeps its place and its time.
    var off: [PlanLine] = []
    var window: WindowID?

    /// No page may say when they sleep.
    var leavesSleepAlone: Bool { hasTrouble || kept.justTheLock }
    var daysDiffer: Bool { kept.keepsUp.contains(.scheduleChanges) }
    /// They set when apps lock, and it isn't counted back from sleep.
    var choosesLock: Bool { leavesSleepAlone || daysDiffer }
    var lockPage: PageID { daysDiffer ? .lockDays : .lockTimes }
    var thinks: Bool { kept.keepsUp.contains(.cantStopThinking) }
  }

  struct Draft: Sendable, Equatable {
    var week: SleepTimes
    var weekend: SleepTimes?
  }

  static let words = SetupWords(name: .current)
  static var shared: SharedWords { words.shared }

  /// The pages to open for someone who hasn't finished, the first at the bottom. Empty once they have,
  /// for someone who had a lock before this, and while nobody can say whether there's a plan.
  public static func unfinished(_ now: Snapshot) -> [PageID] {
    if !hears(now) { return [] }
    guard let kept = now.own[.setup] else { return now.usual == nil ? [.setup] : [] }
    if kept.finished { return [] }
    let reached = landings.firstIndex(of: kept.page) ?? 0
    return Array(landings.prefix(reached + 1))
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State {
    var kept = now.own[.setup] ?? SetupKept()
    let hasTrouble = now.situation.contains(.troubleSleeping)
    // Chosen in Settings, or by another part.
    if now.situation.contains(.justTheLock), !hasTrouble { kept.justTheLock = true }
    return State(kept: kept, hasTrouble: hasTrouble, isUnheard: !hears(now))
  }

  /// What the plan knows of them, for pages that were opened before it could be read.
  private static func heard(_ state: State, _ now: Snapshot) -> State {
    state.isUnheard && hears(now) ? start(.setup, now) : state
  }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if now.lock.isNight { return whileLocked(id, now) }
    if !hears(now), !needsNoPlan.contains(id) { return planAway(id, now) }
    let state = heard(state, now)
    return switch id {
    case .sleepTimes: sleepTimes
    case .keepsUp: keepsUp(state)
    case .howOften: howOften
    case .notTreated: notTreated
    case .aboutCBTI: aboutCBTI
    case .intoBed: intoBed(state, now)
    case .foundTimes: foundTimes(state, now)
    case .typeTimes: typeTimes(state, now)
    case .weekendTimes: weekendTimes(state, now)
    case .lockTimes: lockPage(id, state, now)
    case .lockDays: lockDays(id, state, now)
    case .lockDay: lockDay(state, now)
    case .daySleep: daySleep
    case .whichApps: whichApps
    case .noAccess: noAccess
    case .firstPlan: firstPlan(state, now)
    case .pastLock: pastLock(now)
    case .firstWindow: firstWindow(state, now)
    case .widget: widget
    case .widgetSteps: widgetSteps(now)
    case .justTheLock: justTheLock
    default: hello
    }
  }

  private static func lockedUntil(_ now: Snapshot) -> Date? {
    if case .locked(let span) = now.lock.outlook { span?.unlock } else { nil }
  }

  /// A page left open while the lock comes asks nothing more.
  private static func whileLocked(_ id: PageID, _ now: Snapshot) -> Page {
    let until = lockedUntil(now)
    return Page(
      id, .above, title: until.map { shared.appsLockedUntil(now.clock($0)) } ?? shared.tonight,
      lead: until == nil ? nil : shared.callsStillWork,
      main: PageButton("home", shared.ok, .main))
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if case .leftAlone = input { return now.lock.isNight ? [.fade] : [] }
    if input == .tap("try-again") { return tryAgain }
    if !hears(now), !now.lock.isNight, !needsNoPlan.contains(page) { return [] }
    state = heard(state, now)
    let before = now.own[.setup]
    let steps = answer(input, on: page, &state, now)
    for case .go(let next) in steps where landings.contains(next) { state.kept.page = next }
    // First, so nothing answered is lost if they leave here.
    return (state.kept == before ? [] : state.kept.saving) + steps
  }

  private static let needsNoPlan: Set<PageID> = [.firstWindow, .widget, .widgetSteps]

  /// Whether the plan is here to hear an answer, or there's none yet.
  static func hears(_ now: Snapshot) -> Bool {
    now.planState != .reading && now.planState != .unreadable
  }

  /// Nothing is asked of someone whose earlier answers can't be seen: they could be lost, or be
  /// answered over.
  static func planAway(_ id: PageID, _ now: Snapshot) -> Page {
    guard now.planState == .unreadable else {
      return Page(id, .list, wayOut: .back, title: shared.yourPlan)
    }
    var parts: [Part] = []
    if case .locks(let span?) = now.lock.outlook {
      parts.append(.words(shared.appsStillLock(at: now.clock(span.lock))))
    }
    return Page(
      id, .list, wayOut: .back, title: shared.yourPlan, lead: shared.planCantBeRead, parts: parts,
      main: PageButton("try-again", shared.tryAgain, .main))
  }

  static let tryAgain = (try? OwnCommand("app", "tryAgain")).map { [PageStep.send(.own($0))] } ?? []

  static func step(_ number: Int) -> Phrase { words.step(number, of: Numbers.steps) }
}

extension Snapshot {
  func clock(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }
}
