import Foundation
import Pages
import Promises
import Words

/// Setup for someone who has a lock already. It starts from the lock's own times and apps, and the
/// lock stays exactly as it is until "Start". Leaving is always possible, and Home never waits for it.
extension Setup {
  /// They began again and haven't reached "Start". Home may offer to go on, which opens `.setup`.
  public static func isHalfway(_ now: Snapshot) -> Bool { now.own[.setup]?.isHalfway == true }

  /// Someone still in their first setup has no lock of their own yet: it's paused until "Start".
  static func isAgain(_ page: PageID, _ now: Snapshot) -> Bool {
    page == .setup && now.usual != nil && (now.own[.setup]?.finished != false || hasLock(now))
  }

  /// Their answers from before, with nothing asked yet.
  static func keptAgain(_ now: Snapshot) -> SetupKept {
    var kept = now.own[.setup] ?? SetupKept()
    if let halfway = kept.halfway {
      (kept.answers, kept.halfway) = (halfway, nil)
      return kept
    }
    (kept.page, kept.answered, kept.sawApps, kept.choosesApps) = (.setup, false, false, false)
    (kept.week, kept.weekend, kept.locks) = (nil, nil, nil)
    (kept.finished, kept.owesThePlan, kept.untold) = (false, false, nil)
    if hears(now) { kept.justTheLock = now.situation.contains(.justTheLock) }
    return kept
  }

  /// Until "Start" it's kept beside what their setup says now, which stays finished.
  static func toKeep(_ state: State, _ now: Snapshot) -> SetupKept {
    guard state.isAgain, !state.kept.finished else { return state.kept }
    var kept = now.own[.setup] ?? SetupKept()
    kept.finished = true
    kept.halfway = state.kept.answers
    return kept
  }

  /// Every step before "Start" comes through here, so none of them can reach the lock. The plan hears
  /// at once only what decides whether it may offer an earlier lock, and not even that while it would
  /// take back one agreed for tonight.
  static func heldUntilStart(_ steps: [PageStep], _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    guard state.isAgain, !state.kept.finished else { return steps }
    let waits = locksEarlierTonight(now)
    return steps.compactMap { step -> PageStep? in
      switch step {
      case .send(.plan(.set(.troubleSleeping, false))):
        state.kept.untold?.hasTrouble = false
        state.kept.untold?.answers[PlanQuestion.troubleHowOften.rawValue] = nil
        return step
      case .send(.plan(.set(.troubleSleeping, true))):
        return waits ? wait(&state, now) { $0.hasTrouble = true } : step
      case .send(.plan(.told(let question, let answers))):
        switch PlanQuestion(rawValue: question) {
        case .keepsUp where state.hasTrouble:
          if waits { return wait(&state, now) { $0.hasTrouble = true } }
          return .send(.plan(.set(.troubleSleeping, true)))
        case .lieAwake where answers.isEmpty:
          state.kept.untold?.answers[question] = nil
          return nil
        case .troubleHowOften, .lieAwake:
          return waits ? wait(&state, now) { $0.answers[question] = answers } : step
        default: return nil
        }
      case .send(.plan), .send(.lock), .ask(.screenTime), .ask(.chooseApps): return nil
      default: return step
      }
    }
  }

  private static func wait(_ state: inout State, _ now: Snapshot, _ hold: (inout Untold) -> Void)
    -> PageStep?
  {
    var untold = state.kept.untold ?? Untold(night: now.night)
    hold(&untold)
    state.kept.untold = untold
    return nil
  }

  /// Tonight's lock comes earlier than usual because the plan asked and they agreed.
  private static func locksEarlierTonight(_ now: Snapshot) -> Bool {
    guard now.lock.tonight == .planned, let lock = now.lock.span?.lock,
      let usual = LockTimes(now)?.span(of: now.night, in: now.calendar)
    else { return false }
    return lock < usual.lock
  }

  // MARK: - What "Start" would change

  /// The times the pages start from: what the plan knows, or what the lock's own times come to.
  static func filledIn(_ now: Snapshot) -> Draft? {
    if let found = found(now) { return found }
    guard let lock = LockTimes(now) else { return nil }
    func sleep(_ pair: LockTimes.Pair) -> SleepTimes {
      SleepTimes(asleep: pair.lock.adding(Numbers.lockBefore), awake: pair.unlock)
    }
    return Draft(week: sleep(lock.week), weekend: lock.weekend.map(sleep))
  }

  /// Nil while the lock would stay as it is. `typing` and `bed` are what's on a page now.
  static func newHours(
    _ state: State, _ now: Snapshot, typing: Draft? = nil, bed: TimeOfDay? = nil
  ) -> UsualHours? {
    guard let usual = now.usual else { return nil }
    let hours: UsualHours
    if state.choosesLock {
      guard let own = ownHours(state, now) else { return nil }
      hours = own
    } else {
      let before = now.own[.setup]
      let usedBed = before?.keepsUp.contains(.cantStopThinking) == true ? before?.bed : nil
      let bed = bed ?? countsFromBed(state)
      guard let filled = filledIn(now) else { return nil }
      let times = typing ?? typed(state) ?? filled
      guard times != filled || bed != usedBed || before?.sentLocks == true else { return nil }
      hours = locks(for: times, bed: bed, now).hours
    }
    return hours.isSame(as: usual) ? nil : hours
  }

  private static func typed(_ state: State) -> Draft? {
    state.kept.week.map { Draft(week: $0, weekend: state.kept.weekend) }
  }

  /// The lock as it will be after "Start".
  static func locksAgain(
    _ state: State, _ now: Snapshot, typing: Draft? = nil, bed: TimeOfDay? = nil
  ) -> LockTimes? {
    newHours(state, now, typing: typing, bed: bed).flatMap(LockTimes.init(hours:))
      ?? LockTimes(now)
  }

  // MARK: - "Start"

  /// Everything that waited, and the lock's times only if they're to change.
  static func startAgain(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    let new = newHours(state, now)
    state.change = now.usual.flatMap { was in new.map { Change(was: was, wanted: $0) } }
    var steps = answersHeld(state, now)
    state.kept.untold = nil
    if state.choosesLock {
      if let own = new ?? (now.own[.setup]?.sentLocks == true ? nil : now.usual) {
        steps.append(.send(.plan(.lockTimes(own))))
      }
      state.kept.sentLocks = true
    } else if new != nil {
      (state.kept.sentLocks, state.kept.locks) = (false, nil)
      let times = typed(state) ?? filledIn(now)
      if let found = found(now), times == found {
        // The plan has these already, and the lock follows them again.
        steps.append(.send(.plan(.lockTimes(UsualHours(byWeekday: [:])))))
      } else if let times {
        (state.kept.week, state.kept.weekend) = (times.week, times.weekend)
        steps += typedTimes(&state)
      }
    }
    if case .paused = now.lock.state { steps.append(.send(.lock(.resume))) }
    state.kept.finished = true
    return steps
  }

  private static func answersHeld(_ state: State, _ now: Snapshot) -> [PageStep] {
    var steps: [PageStep] = []
    if !state.hasTrouble, now.situation.contains(.troubleSleeping) {
      steps.append(.send(.plan(.set(.troubleSleeping, false))))
    }
    steps += tellKeepsUp(state) + (state.kept.untold?.steps ?? [])
    if state.kept.justTheLock != now.situation.contains(.justTheLock) {
      steps.append(told(.justTheLock, state.kept.justTheLock ? "yes" : "no"))
    }
    if state.kept.sleepsInDay != (now.own[.setup]?.sleepsInDay ?? false) {
      steps.append(told(.sleepsInDay, state.kept.sleepsInDay ? "yes" : "no"))
    }
    if state.thinks, !state.choosesLock { return steps + tellBed(state, now) }
    return steps + [.send(.plan(.told(question: PlanQuestion.bedTime.rawValue, answers: [])))]
  }
}

extension UsualHours {
  func isSame(as other: UsualHours) -> Bool {
    (1...7).allSatisfy { day in
      byWeekday[day].map { $0.isSame(as: other.byWeekday[day]) } ?? (other.byWeekday[day] == nil)
    }
  }
}
