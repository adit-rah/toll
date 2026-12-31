import Foundation
import Pages
import Promises
import TellUsPages

extension Setup {
  // MARK: - Times

  static func use(_ page: PageID, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    if state.choosesLock {
      if state.daysDiffer, !canKeep(dayDraft(state, now)) { return [] }
      // A weekend left as that page showed it is still a weekend.
      if page == .weekendTimes, !state.daysDiffer, lockDraft(state, now).weekend == nil {
        setWeekendLock(true, &state, now)
      }
      useLocks(&state, now)
      return state.kept.answered ? afterTimes(&state, now) : [.go(.keepsUp)]
    }
    let draft = draft(state, now)
    state.kept.week = draft.week
    state.kept.weekend =
      draft.weekend ?? (page == .weekendTimes ? weekend(after: draft.week) : nil)
    state.draft = nil
    state.agreedToTimes = true
    if state.isAgain, let filled = filledIn(now), state.kept.week == filled.week,
      state.kept.weekend == filled.weekend
    {
      (state.kept.week, state.kept.weekend) = (nil, nil)
    }
    if !state.kept.answered { return [.go(.keepsUp)] }
    if state.thinks, state.kept.bed == nil { return [.go(.intoBed)] }
    return afterTimes(&state, now)
  }

  private static func afterTimes(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    state.kept.sawApps ? toPlan(&state, now) : [.go(.whichApps)]
  }

  static func setBed(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    state.kept.bed = bed(state, now)
    state.bed = nil
    return tellBed(state, now) + afterTimes(&state, now)
  }

  /// Someone who may lie awake is never offered an earlier night. Close to sleep it stays unanswered,
  /// and the plan offers none until it has asked.
  static func tellBed(_ state: State, _ now: Snapshot) -> [PageStep] {
    guard let bed = state.kept.bed else { return [] }
    let asleep = state.kept.week?.asleep ?? found(now)?.week.asleep
    let early = asleep.map { bed.minutes(to: $0) > Numbers.lyingAwake } ?? false
    return [
      told(.bedTime, "\(bed.minutes)"),
      .send(.plan(.told(question: PlanQuestion.lieAwake.rawValue, answers: early ? ["yes"] : []))),
    ]
  }

  static func sleepsInDay(_ yes: Bool, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    state.kept.sleepsInDay = yes
    if yes { return toPlan(&state, now) }
    return [told(.sleepsInDay, "no"), .go(state.choosesLock ? state.lockPage : .typeTimes)]
  }

  /// Only what they chose or typed. Times the plan found itself stay the plan's.
  private static func ownLocks(_ state: State, _ now: Snapshot) -> UsualHours? {
    state.choosesLock ? ownHours(state, now) : nil
  }

  private static func locksInDay(_ state: State, _ now: Snapshot) -> Bool {
    dayLocks(state, now).contains { $0.isInDay }
  }

  /// One time is said only where every evening has it.
  static func oneDayLockTime(_ state: State, _ now: Snapshot) -> TimeOfDay? {
    let locks = Set(dayLocks(state, now))
    return locks.count == 1 ? locks.first.flatMap { $0.isInDay ? $0 : nil } : nil
  }

  private static func dayLocks(_ state: State, _ now: Snapshot) -> [TimeOfDay] {
    let locks: [TimeOfDay]
    if state.isAgain {
      let hours = locksAgain(state, now)?.hours
      locks = hours?.byWeekday.sorted { $0.key < $1.key }.map(\.value.lock) ?? []
    } else if let own = ownLocks(state, now) {
      locks = own.byWeekday.sorted { $0.key < $1.key }.map(\.value.lock)
    } else {
      let known: LockTimes?
      if let week = state.kept.week {
        let typed = Draft(week: week, weekend: state.kept.weekend)
        known = self.locks(for: typed, bed: countsFromBed(state), now)
      } else {
        known = LockTimes(now)
      }
      locks = [known?.week.lock, known?.weekend?.lock].compactMap { $0 }
    }
    return locks
  }

  /// Gives the plan everything it needs to draw itself. Typed times reach the lock with it, before
  /// anyone has agreed to them, so the lock is paused until "Start".
  static func toPlan(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    let inDay = locksInDay(state, now)
    if inDay, !state.kept.sleepsInDay { return [.go(.daySleep)] }
    if state.isAgain {
      state.kept.sleepsInDay = inDay
      return [.go(.firstPlan)]
    }
    var steps: [PageStep] = []
    let own = ownLocks(state, now)
    if now.usual == nil, own != nil || state.kept.week != nil || inDay {
      state.kept.holds = true
      steps.append(pause)
    }
    if inDay {
      steps.append(told(.sleepsInDay, "yes"))
    } else if state.kept.sleepsInDay {
      state.kept.sleepsInDay = false
      steps.append(told(.sleepsInDay, "no"))
    }
    if state.choosesLock {
      // They chose the lock's own time, so nothing else may set it.
      state.kept.bed = nil
      steps.append(.send(.plan(.told(question: PlanQuestion.bedTime.rawValue, answers: []))))
    } else if state.thinks {
      steps += tellBed(state, now)
    }
    if let own {
      state.kept.sentLocks = true
      steps.append(.send(.plan(.lockTimes(own))))
    } else if !state.choosesLock {
      let back = takeBackLocks(&state)
      steps += back.isEmpty ? typedTimes(&state) : back
    }
    return steps + [.go(.firstPlan)]
  }

  /// Nothing when there are none, and then the plan uses what it found.
  static func typedTimes(_ state: inout State) -> [PageStep] {
    guard let week = state.kept.week else { return [] }
    let weekend = state.kept.weekend ?? (state.kept.sentWeekend ? week : nil)
    if weekend != nil { state.kept.sentWeekend = true }
    return [usual(week, weekend: false)] + (weekend.map { [usual($0, weekend: true)] } ?? [])
  }

  private static func usual(_ times: SleepTimes, weekend: Bool) -> PageStep {
    .send(.plan(.usualTimes(asleep: times.asleep, awake: times.awake, weekend: weekend)))
  }

  private static let pause = PageStep.send(.lock(.pause(.chosen, until: nil)))

  // MARK: - Apps, the plan and starting

  static func aboutThePlan(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap("choose") where state.isAgain && !state.kept.finished:
      state.kept.choosesApps = true
      return leaveApps(page, &state, now)
    case .tap("choose"):
      return [.ask(now.allowed[.screenTime] == true ? .chooseApps : .screenTime)]
    // "Start" has been tapped already, and the list is what's left of it.
    case .answered(.screenTime, true) where state.isAgain: return [.ask(.chooseApps)]
    // iPhone's list never opens by itself: its question about Screen Time is still leaving the screen.
    case .answered(.screenTime, true): return page == .noAccess ? [.go(.whichApps)] : []
    case .answered(.screenTime, false) where state.isAgain,
      .answered(.chooseApps, _) where state.isAgain:
      state.kept.choosesApps = false
      return page == .started ? [] : askOrGo(on: page, state, now)
    case .answered(.screenTime, false): return page == .noAccess ? [] : [.go(.noAccess)]
    case .answered(.chooseApps, _), .tap("no-lock"), .tap("keep-apps"):
      state.kept.choosesApps = false
      return leaveApps(page, &state, now)
    case .tap("times"): return [.go(state.choosesLock ? state.lockPage : .typeTimes)]
    case .tap("how-sleep-works"): return [.go(.howSleepWorks)]
    case .toggle(let id, let on): return toggle(id, on, &state, now)
    case .tap("start"):
      if page == .firstPlan, isPastLock(state, now) { return [.go(.pastLock)] }
      return start(on: page, &state, now)
    case .answered(.notifications, _): return [.go(afterStart(page, state, now))]
    case .tap("tomorrow"): return start(on: page, &state, now)
    case .tap("lock-now"):
      // Apps or access may have gone since the page was drawn. It then says so, and Goodnight can't.
      let times = state.isAgain ? locksAgain(state, now) : LockTimes(now)
      guard canLockNow(state, now), let on = times?.on(now), mayLockNow(on, now) else { return [] }
      return start(&state, now) + [.send(.lock(.lockNow(from: .app))), .go(.goodnight)]
    case .tap("fix"):
      (state.kept.finished, state.change) = (false, nil)
      return [.go(state.choosesLock ? state.lockPage : .typeTimes)]
    case .choose("window", let id):
      state.window = WindowID(rawValue: id)
      return []
    case .tap("hang"):
      let next: PageStep = state.isOnItsOwn ? .close : .go(.keepsUp)
      return [.send(.window(.use(window(state, now)))), next]
    default: return []
    }
  }

  /// A lock whose time has begun stays open. The lock starts at its next time, whichever button this is.
  private static func start(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    if state.isAgain { return startAgain(&state, now) }
    state.kept.finished = true
    state.kept.firstEvening = firstEvening(now)
    return [told(.start, "yes"), .send(.lock(.resume))]
  }

  /// Whether the time to lock has begun, which is asked about before anything starts. A lock that's
  /// there already and stays as it is needs no such question.
  private static func isPastLock(_ state: State, _ now: Snapshot) -> Bool {
    guard state.isAgain else { return canLock(now) && LockTimes(now)?.on(now) != nil }
    var isPaused = false
    if case .paused = now.lock.state { isPaused = true }
    return !now.lock.isNight && willLock(state, now)
      && (isPaused || newHours(state, now) != nil) && locksAgain(state, now)?.on(now) != nil
  }

  private static func start(on page: PageID, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    let steps = start(&state, now)
    guard state.isAgain, state.kept.choosesApps else {
      return steps + askOrGo(on: page, state, now)
    }
    return steps + [.ask(now.allowed[.screenTime] == true ? .chooseApps : .screenTime)]
  }

  private static func leaveApps(_ page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    state.kept.sawApps = true
    return page == .firstPlan ? [] : toPlan(&state, now)
  }

  /// Notifications are asked for here because the reminder is the first thing that needs them.
  private static func askOrGo(on page: PageID, _ state: State, _ now: Snapshot) -> [PageStep] {
    let reminds = canLock(now) && now.plan?.line(.reminder) != nil
    return reminds && now.allowed[.notifications] == nil
      ? [.ask(.notifications)] : [.go(afterStart(page, state, now))]
  }

  /// Someone setting up in bed is done. Whatever we'd ask them can wait.
  private static func afterStart(_ page: PageID, _ state: State, _ now: Snapshot) -> PageID {
    if state.isAgain { return .started }
    return page == .pastLock ? .tonight : TellUs.afterSetup(now)
  }

  private static func toggle(_ id: String, _ on: Bool, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    guard let kind = PlanLineKind(rawValue: id) else { return [] }
    if on { return [.send(.plan(.add(kind)))] }
    if let line = now.plan?.line(kind) {
      state.off.removeAll { $0.kind == kind }
      state.off.append(line)
    }
    return [.send(.plan(.remove(kind)))]
  }
}
