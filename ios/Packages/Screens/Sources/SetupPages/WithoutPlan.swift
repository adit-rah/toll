import Pages
import Promises
import Words

/// While the plan can't be read, someone setting up can still have the lock and nothing else. The lock
/// doesn't need a plan. What only the plan would keep is told to it once it's back.
extension Setup {
  private static let needsNoPlan: Set<PageID> = [.firstWindow, .widgetOffer, .widgetSteps]
  private static let ofTheLock: Set<PageID> = [
    .lockTimes, .lockDays, .lockDay, .daySleep, .whichApps, .noAccess, .firstPlan, .pastLock,
    .started,
  ]

  /// Whether the plan is here to hear an answer, or there's none yet.
  static func hears(_ now: Snapshot) -> Bool {
    now.planState != .reading && now.planState != .unreadable
  }

  static func canAnswer(_ input: PageInput, _ id: PageID, _ state: State, _ now: Snapshot) -> Bool {
    canShow(id, state, now) || input == .tap("lock-only") && now.planState == .unreadable
  }

  static func canShow(_ id: PageID, _ state: State, _ now: Snapshot) -> Bool {
    if hears(now) || needsNoPlan.contains(id) { return true }
    guard now.planState == .unreadable else { return false }
    return id == .justTheLock || state.kept.justTheLock && ofTheLock.contains(id)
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
    let kept = now.own[.setup]
    let isSettingUp = kept.map { !$0.finished } ?? (now.usual == nil)
    return Page(
      id, .list, wayOut: .back, title: shared.yourPlan, lead: shared.planCantBeRead, parts: parts,
      main: PageButton("try-again", shared.tryAgain, .main),
      others: isSettingUp ? [PageButton("lock-only", words.nothingElse)] : [])
  }

  static let tryAgain = (try? OwnCommand("app", "tryAgain")).map { [PageStep.send(.own($0))] } ?? []

  /// The page before "Start" for the lock and nothing else.
  static func onlyTheLock(_ times: LockTimes, _ state: State, _ now: Snapshot) -> Page {
    let why = inTheWay(now)
    return Page(
      .firstPlan, .list, wayOut: .back, step: step(5, state), title: words.justTheLock,
      parts: why.map(nothingLocks) ?? whenItLocks(times, now),
      main: PageButton(
        "start", why == nil ? words.startTonight : words.startWithoutLocking, .main), evening: 1)
  }

  /// The plan takes nothing now, so times go straight to the lock.
  static func aroundThePlan(_ steps: [PageStep], _ state: inout State) -> [PageStep] {
    steps.compactMap { step in
      guard case .send(.plan(let command)) = step else { return step }
      if case .lockTimes(let hours) = command { return .send(.lock(.setUsual(hours))) }
      if case .told = command { state.kept.owesThePlan = true }
      return nil
    }
  }

  /// What the plan hasn't heard, now that it can. The app sends this when it opens, or the plan would
  /// go on about the sleep of someone who chose just the lock.
  public static func owed(_ now: Snapshot) -> [PageStep] {
    guard hears(now), var kept = now.own[.setup] else { return [] }
    let steps = owed(&kept, now)
    let ends = !kept.finished && isOver(kept, now)
    // Closed as "Start" was written: it's finished here, with all that "Start" keeps.
    if ends {
      kept.finished = true
      kept.firstEvening = kept.firstEvening ?? firstEvening(now)
    }
    return steps.isEmpty && !ends ? [] : kept.saving + steps
  }

  static func owed(_ kept: inout SetupKept, _ now: Snapshot) -> [PageStep] {
    guard hears(now) else { return [] }
    let late = [kept.untold, kept.halfway?.untold].compactMap { $0 }.filter { $0.night < now.night }
    if !late.isEmpty {
      kept.untold = nil
      kept.halfway?.untold = nil
    }
    return late.flatMap(\.steps) + owedWithoutPlan(&kept, now)
  }

  private static func owedWithoutPlan(_ kept: inout SetupKept, _ now: Snapshot) -> [PageStep] {
    guard kept.owesThePlan else { return [] }
    kept.owesThePlan = false
    var steps = kept.justTheLock ? [told(.justTheLock, "yes")] : []
    if kept.sleepsInDay { steps.append(told(.sleepsInDay, "yes")) }
    if kept.justTheLock, let usual = now.usual { steps.append(.send(.plan(.lockTimes(usual)))) }
    return steps
  }
}
