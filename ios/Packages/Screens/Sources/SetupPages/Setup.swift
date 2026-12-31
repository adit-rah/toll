import Foundation
import Pages
import Promises
import Words

/// The first pages anyone sees: a window, what keeps them up, when they sleep, which apps lock and the
/// plan that follows. Every step works with nothing allowed and nothing known.
public enum Setup: Feature {
  public static let pages: [PageID] = [
    .setup, .keepsUp, .howOften, .notTreated, .aboutCBTI, .intoBed, .foundTimes,
    .typeTimes, .weekendTimes, .lockTimes, .lockDays, .lockDay, .daySleep, .whichApps, .noAccess,
    .firstPlan, .pastLock, .started,
    .firstWindow, .widgetOffer, .widgetSteps, .justTheLock,
  ]
  /// Where someone who left comes back to. The pages between them come again, with the same answers
  /// filled in.
  static let landings: [PageID] = [
    .setup, .firstWindow, .keepsUp, .typeTimes, .whichApps, .firstPlan,
  ]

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
    /// There's a lock already, and it stays as it is until "Start".
    var isAgain = false
    /// They've said yes to the times on a page, also where those were the lock's own.
    var agreedToTimes = false
    /// What "Start" asked the lock for, and what it had. Nil when that was no change.
    var change: Change?
    /// A page opened by another one long after setup.
    var isOnItsOwn = false

    /// No page may say when they sleep.
    var leavesSleepAlone: Bool { hasTrouble || kept.justTheLock }
    var daysDiffer: Bool { kept.keepsUp.contains(.scheduleChanges) }
    /// They set when apps lock, and it isn't counted back from sleep.
    var choosesLock: Bool { leavesSleepAlone || daysDiffer }
    var lockPage: PageID { daysDiffer ? .lockDays : .lockTimes }
    var thinks: Bool { kept.keepsUp.contains(.cantStopThinking) }
    /// How far setup's evening has gone on a step. A page opened later has its own hour.
    func hour(_ step: Int) -> Double? {
      isOnItsOwn ? nil : Double(step - 1) / Double(Numbers.steps - 1)
    }
  }

  struct Change: Sendable, Equatable {
    let was: UsualHours
    let wanted: UsualHours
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
    if !hears(now) {
      // Their lock is paused until "Start", so they're not left without a way there.
      guard now.planState == .unreadable, let kept = now.own[.setup], !kept.finished, !hasLock(now)
      else {
        return []
      }
      return [landings.contains(kept.page) ? kept.page : .setup]
    }
    // A new iPhone has its lock times and not what keeps them up, so that's asked again.
    let lost = now.facts.value(.planAsks, at: now.now)?.contains(.keepsUp) == true
    guard let kept = now.own[.setup] else { return now.usual == nil || lost ? [.setup] : [] }
    if kept.finished || isOver(kept, now) { return [] }
    // It begins again beside the lock that's there, which it leaves alone.
    if hasLock(now) { return [.setup] }
    // A version that asked for their times first kept that page. None of the steps before is done.
    let page = kept.page == .sleepTimes ? .firstWindow : kept.page
    let reached = landings.firstIndex(of: page) ?? 0
    return landings.prefix(reached + 1).map { $0 == .typeTimes ? timesPage(kept, now) : $0 }
  }

  /// Times nobody typed are shown as found, so "Use these times" never makes them theirs.
  private static func timesPage(_ kept: SetupKept, _ now: Snapshot) -> PageID {
    let state = start(now, isAgain: false)
    let isFound = found(now) != nil && now.plan?.from != .typed
    return !state.choosesLock && kept.week == nil && isFound ? .foundTimes : .typeTimes
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State {
    var state = start(now, isAgain: isAgain(page, now))
    // Opened from elsewhere once setup is done, a page isn't a step of it.
    state.isOnItsOwn = state.kept.finished && !state.isAgain && page != .setup
    return state
  }

  private static func start(_ now: Snapshot, isAgain: Bool) -> State {
    var kept = isAgain ? keptAgain(now) : now.own[.setup] ?? SetupKept()
    // What's only taken to be careful is never read back as their answer.
    let hasTrouble =
      hears(now) && now.situation.contains(.troubleSleeping)
      || isAgain && kept.untold?.hasTrouble == true
    // Chosen in Settings, or by another part.
    if hears(now), now.situation.contains(.justTheLock), !hasTrouble { kept.justTheLock = true }
    return State(
      kept: kept, hasTrouble: hasTrouble, isUnheard: !hears(now), isAgain: isAgain)
  }

  /// What the plan knows of them, for pages that were opened before it could be read.
  private static func heard(_ state: State, _ now: Snapshot) -> State {
    guard state.isUnheard, hears(now) else { return state }
    var heard = start(now, isAgain: state.isAgain && !state.kept.finished)
    heard.isOnItsOwn = state.isOnItsOwn
    return heard
  }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    var page = drawn(id, state, now)
    // Setup's count belongs to setup: the same pages opened later have none.
    if state.isOnItsOwn { page.step = nil }
    return page
  }

  private static func drawn(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if now.lock.isNight { return whileLocked(id, state, now) }
    if !canShow(id, state, now) { return planAway(id, now) }
    let state = heard(state, now)
    return switch id {
    case .keepsUp: keepsUp(state)
    case .howOften: howOften(state)
    case .notTreated: notTreated(state)
    case .aboutCBTI: aboutCBTI(state)
    case .intoBed: intoBed(state, now)
    case .foundTimes: foundTimes(state, now)
    case .typeTimes: typeTimes(state, now)
    case .weekendTimes: weekendTimes(state, now)
    case .lockTimes: lockPage(id, state, now)
    case .lockDays: lockDays(id, state, now)
    case .lockDay: lockDay(state, now)
    case .daySleep: daySleep(state, now)
    case .whichApps: state.isAgain ? appsAgain(state, now) : whichApps(state, now)
    case .noAccess: noAccess(state)
    case .firstPlan: state.isAgain ? planAgain(state, now) : firstPlan(state, now)
    case .pastLock: pastLock(state, now)
    case .started: started(state, now)
    case .firstWindow: firstWindow(state, now)
    case .widgetOffer: widgetOffer
    // One page: the widget with their own time, and how to add it.
    case .widgetSteps: widgetSteps(now)
    case .justTheLock: justTheLock(state, now)
    default: hello(state.isAgain ? .close : nil)
    }
  }

  private static func lockedUntil(_ now: Snapshot) -> Date? {
    if case .locked(let span) = now.lock.outlook { span?.unlock } else { nil }
  }

  /// A page left open while the lock comes asks nothing more.
  private static func whileLocked(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let until = lockedUntil(now)
    return Page(
      id, .view, title: until.map { shared.appsLockedUntil(now.clock($0)) } ?? shared.tonight,
      lead: until == nil ? nil : shared.callsStillWork,
      parts: state.change != nil && waits(now) ? [.words(words.newTimesWait)] : [],
      main: PageButton("home", shared.ok, .main))
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if case .leftAlone = input { return now.lock.isNight ? [.fade] : [] }
    if input == .tap("try-again") { return tryAgain }
    if !now.lock.isNight, !canAnswer(input, page, state, now) { return [] }
    state = heard(state, now)
    // Tonight keeps this one, also while a page of setup is open.
    if now.own[.setup]?.openedWidget == true { state.kept.openedWidget = true }
    let before = state.isAgain ? toKeep(state, now) : now.own[.setup]
    let late = heldUntilStart(owed(&state.kept, now), &state, now)
    let answered = answer(input, on: page, &state, now)
    var steps = heldUntilStart(answered, &state, now)
    if !hears(now) { steps = aroundThePlan(steps, &state) }
    for case .go(let next) in steps where landings.contains(next) { state.kept.page = next }
    // First, so nothing answered is lost if they leave here.
    let kept = toKeep(state, now)
    return late + (kept == before ? [] : kept.saving) + steps
  }

  static func step(_ number: Int) -> Phrase { words.step(number, of: Numbers.steps) }
}

extension Snapshot {
  func clock(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }
}
