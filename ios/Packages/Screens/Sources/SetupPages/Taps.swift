import Pages
import Promises

extension Setup {
  static func answer(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if page == .offers, let steps = answerOffer(input, &state, now) { return steps }
    switch input {
    // Whoever sees the widget on the Home Screen says so.
    case .tap("home"), .tap("skip-widget"), .answered(.widgetGallery, true): return [.close]
    case .tap("show-widget"): return [.go(.widgetSteps)]
    case .tap("begin"):
      let isHalfway = state.isAgain && state.kept.page != .setup
      return [.go(isHalfway && landings.contains(state.kept.page) ? state.kept.page : .keepsUp)]
    case .tap("health"):
      return now.allowed[.health] == true ? useHealth(page, &state, now) : [.ask(.health)]
    // iPhone never says whether they said no, and an empty Health looks the same.
    case .answered(.health, _): return useHealth(page, &state, now)
    case .tap("type"), .tap("change"): return [.go(.typeTimes)]
    case .tap("weekends"): return [.go(.weekendTimes)]
    case .tap("same"):
      if state.choosesLock {
        setWeekendLock(false, &state, now)
        return page == .weekendTimes ? [.back] : []
      }
      var draft = draft(state, now)
      draft.weekend = nil
      state.draft = draft
      return [.back]
    case .tap(let row) where row.hasPrefix("evening-"):
      guard let day = Int(row.dropFirst("evening-".count)), (1...7).contains(day) else { return [] }
      state.evening = day
      return [.go(.lockDay)]
    case .tap("back"): return [.back]
    case .step(let id, let by) where id.hasSuffix("lock"):
      moveLock(id, by: by * Numbers.step, &state, now)
    case .step("bed", let by): moveBed(by: by * Numbers.step, &state, now)
    case .step(let id, let by): move(id, by: by * Numbers.step, &state, now)
    case .tap("use"), .tap("use-both"): return use(page, &state, now)
    case .tap("bed-set"): return setBed(&state, now)
    case .tap("use-found"):
      return [.go(state.thinks && state.kept.bed == nil ? .intoBed : .whichApps)]
    case .tap("day-yes"), .tap("day-no"): return sleepsInDay(input == .tap("day-yes"), &state, now)
    case .tap("find"): return Links.findingCBTI.map { [.openLink($0)] } ?? []
    case .choose("keeps", _), .tap("often-often"), .tap("often-less"), .tap("often-unsure"),
      .tap("answered"), .tap("lock-only"),
      .tap("cbt-i"), .tap("go-on"), .tap("just-lock"), .tap("whole-plan"):
      return aboutThem(input, &state, now)
    default: return aboutThePlan(input, on: page, &state, now)
    }
    return []
  }

  /// Times typed before give way, if there's anything to put in their place.
  private static func useHealth(_ page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    if !state.leavesSleepAlone, now.plan?.from != .typed, found(now) != nil {
      (state.kept.week, state.kept.weekend) = (nil, nil)
    }
    var next = state.kept.answered ? afterAnswers(state, now) : .keepsUp
    // What was found is shown before anything is counted from it.
    if page == .askTimes, next == .intoBed, state.kept.week == nil { next = .foundTimes }
    // With nothing found, the page they're on says so.
    return next == page ? [] : [.go(next)]
  }

  // MARK: - What keeps them up

  private static func aboutThem(_ input: PageInput, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    switch input {
    case .choose("keeps", let id): return tick(id, &state)
    case .tap("answered"):
      state.kept.answered = true
      let told = tellKeepsUp(state) + wholePlan(&state) + takeBackLocks(&state)
      return told + [.go(state.hasTrouble ? .howOften : afterAnswers(state, now))]
    case .tap("often-often"), .tap("often-less"), .tap("often-unsure"):
      guard case .tap(let id) = input else { return [] }
      let answer = String(id.dropFirst("often-".count))
      return [
        told(.troubleHowOften, answer),
        .go(answer == "often" ? .notTreated : afterAnswers(state, now)),
      ]
    case .tap("cbt-i"): return [.go(.aboutCBTI)]
    case .tap("go-on"): return [.go(afterAnswers(state, now))]
    case .tap("lock-only"): return [.go(.justTheLock)]
    case .tap("just-lock"):
      state.kept.justTheLock = true
      let steps = [told(.justTheLock, "yes")]
      // Opened from Settings, it's one page and not a step.
      guard isSettingUp(state, now) else { return steps + [.close] }
      state.kept.answered = true
      return steps + [.go(afterAnswers(state, now))]
    case .tap("whole-plan"):
      return wholePlan(&state) + takeBackLocks(&state) + [isSettingUp(state, now) ? .back : .close]
    default: return []
    }
  }

  static func isSettingUp(_ state: State, _ now: Snapshot) -> Bool {
    state.isAgain || !state.kept.finished && (now.own[.setup] != nil || now.usual == nil)
  }

  /// The plan hears each tick as it's made, so whoever leaves here has still said it.
  private static func tick(_ id: String, _ state: inout State) -> [PageStep] {
    guard let reason = KeptUpBy(rawValue: id) else { return [] }
    if reason == .troubleSleeping {
      state.hasTrouble.toggle()
      // How often goes with it. The plan would keep that otherwise, and nobody could take it back.
      let taken = PageStep.send(.plan(.set(.troubleSleeping, false)))
      return (state.hasTrouble ? [] : [taken]) + tellKeepsUp(state)
    }
    let ticked = Set(state.kept.keepsUp).symmetricDifference([reason])
    state.kept.keepsUp = KeptUpBy.allCases.filter(ticked.contains)
    return tellKeepsUp(state)
  }

  static func tellKeepsUp(_ state: State) -> [PageStep] {
    let all = state.kept.keepsUp + (state.hasTrouble ? [.troubleSleeping] : [])
    return [
      .send(.plan(.told(question: PlanQuestion.keepsUp.rawValue, answers: all.map(\.rawValue))))
    ]
  }

  /// Takes back "just the lock", and nothing that anyone said about their sleep.
  private static func wholePlan(_ state: inout State) -> [PageStep] {
    guard state.kept.justTheLock else { return [] }
    state.kept.justTheLock = false
    return [told(.justTheLock, "no")]
  }

  /// Which page the answers lead to.
  static func afterAnswers(_ state: State, _ now: Snapshot) -> PageID {
    if state.daysDiffer { return .lockDays }
    if state.isAgain, state.leavesSleepAlone {
      return state.kept.locks == nil && !state.agreedToTimes ? .lockTimes : .whichApps
    }
    let hasTimes = state.kept.week != nil || LockTimes(now) != nil
    if state.leavesSleepAlone { return hasTimes ? .whichApps : .lockTimes }
    if !hasTimes { return now.allowed[.health] == nil ? .askTimes : .typeTimes }
    if state.thinks { return .intoBed }
    if state.kept.week != nil || state.isAgain && state.agreedToTimes { return .whichApps }
    // Times they typed once aren't found anywhere.
    return state.isAgain && (found(now) == nil || now.plan?.from == .typed)
      ? .typeTimes : .foundTimes
  }

  static func told(_ question: PlanQuestion, _ answers: String...) -> PageStep {
    .send(.plan(.told(question: question.rawValue, answers: answers)))
  }
}
