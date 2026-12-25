import Foundation
import Promises

extension Setup {
  // MARK: - Times

  static func use(_ page: PageID, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    let draft = draft(state, now)
    state.kept.week = draft.week
    let showedTwo = page == .weekendTimes && !state.leavesSleepAlone
    state.kept.weekend = draft.weekend ?? (showedTwo ? weekend(after: draft.week) : nil)
    state.draft = nil
    if !state.kept.answered { return [.go(.keepsUp)] }
    if state.thinks, !state.leavesSleepAlone, state.kept.bed == nil { return [.go(.intoBed)] }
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
  private static func tellBed(_ state: State, _ now: Snapshot) -> [PageStep] {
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
    return [told(.sleepsInDay, "no"), .go(state.leavesSleepAlone ? .lockTimes : .typeTimes)]
  }

  private static func locksInDay(_ state: State, _ now: Snapshot) -> Bool {
    let locks: [TimeOfDay]
    if let week = state.kept.week {
      let times = Self.locks(
        for: Draft(week: week, weekend: state.kept.weekend), bed: countsFromBed(state), now)
      locks = [times.week, times.weekend].compactMap { $0?.lock }
    } else {
      let known = LockTimes(now.plan)
      locks = [known?.week, known?.weekend].compactMap { $0?.lock }
    }
    return locks.contains(where: Numbers.dayLock.contains)
  }

  /// Gives the plan everything it needs to draw itself. Typed times reach the lock with it, before
  /// anyone has agreed to them, so the lock is paused until "Start".
  static func toPlan(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    let inDay = locksInDay(state, now)
    if inDay, !state.kept.sleepsInDay { return [.go(.daySleep)] }
    var steps: [PageStep] = []
    let week = state.kept.week
    if now.usual == nil, week != nil || inDay { steps.append(pause) }
    if inDay {
      steps.append(told(.sleepsInDay, "yes"))
    } else if state.kept.sleepsInDay {
      state.kept.sleepsInDay = false
      steps.append(told(.sleepsInDay, "no"))
    }
    if state.leavesSleepAlone {
      // They chose the lock's own time, so nothing else may set it.
      state.kept.bed = nil
      steps.append(.send(.plan(.told(question: PlanQuestion.bedTime.rawValue, answers: []))))
    } else if state.thinks {
      steps += tellBed(state, now)
    }
    if let week {
      steps.append(usual(week, weekend: false))
      if let weekend = state.kept.weekend ?? (state.kept.sentWeekend ? week : nil) {
        steps.append(usual(weekend, weekend: true))
        state.kept.sentWeekend = true
      }
    }
    return steps + [.go(.firstPlan)]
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
    case .tap("choose"):
      return [.ask(now.allowed[.screenTime] == true ? .chooseApps : .screenTime)]
    case .answered(.screenTime, true): return [.ask(.chooseApps)]
    case .answered(.screenTime, false): return page == .noAccess ? [] : [.go(.noAccess)]
    case .answered(.chooseApps, _), .tap("no-lock"):
      state.kept.sawApps = true
      return page == .firstPlan ? [] : toPlan(&state, now)
    case .tap("times"): return [.go(state.leavesSleepAlone ? .lockTimes : .typeTimes)]
    case .tap("how-sleep-works"): return [.go(.howSleepWorks)]
    case .toggle(let id, let on): return toggle(id, on, &state, now)
    case .tap("start"):
      if page == .firstPlan, canLock(now), LockTimes(now.plan)?.on(now) != nil {
        return [.go(.pastLock)]
      }
      return start(&state) + askOrGo(on: page, now)
    case .answered(.notifications, _): return [.go(afterStart(page))]
    case .tap("tomorrow"):
      return start(&state) + askOrGo(on: page, now)
    case .tap("lock-now"):
      return start(&state) + [.send(.lock(.lockNow(from: .app))), .go(.goodnight)]
    case .choose("window", let id):
      state.window = WindowID(rawValue: id)
      return []
    case .tap("hang"): return [.send(.window(.use(window(state, now)))), .go(.widget)]
    case .tap("show-me"): return [.go(.widgetSteps)]
    default: return []
    }
  }

  /// A lock whose time has begun stays open. The lock starts at its next time, whichever button this is.
  private static func start(_ state: inout State) -> [PageStep] {
    state.kept.finished = true
    return [told(.start, "yes"), .send(.lock(.resume))]
  }

  /// Notifications are asked for here because the reminder is the first thing that needs them.
  private static func askOrGo(on page: PageID, _ now: Snapshot) -> [PageStep] {
    let reminds = canLock(now) && now.plan?.line(.reminder) != nil
    return reminds && now.allowed[.notifications] == nil
      ? [.ask(.notifications)] : [.go(afterStart(page))]
  }

  /// Someone setting up in bed is done. The window and the widget can wait.
  private static func afterStart(_ page: PageID) -> PageID {
    page == .pastLock ? .tonight : .firstWindow
  }

  private static func toggle(_ id: String, _ on: Bool, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    guard let kind = PlanLineKind(rawValue: id) else { return [] }
    if on {
      state.off.removeAll { $0.kind == kind }
      return [.send(.plan(.add(kind)))]
    }
    if let line = now.plan?.line(kind), !state.off.contains(where: { $0.kind == kind }) {
      state.off.append(line)
    }
    return [.send(.plan(.remove(kind)))]
  }
}
