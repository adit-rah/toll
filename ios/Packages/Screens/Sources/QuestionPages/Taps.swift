import Promises

extension Questions {
  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    // Once apps are locked, a phone left face up goes dark.
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    // A page left open while the lock came has nothing to send.
    if now.lock.isNight { return [] }
    if input == .tap("not-now") { return notNow(page) + [.close] }
    switch (page, input) {
    case (.moreOrSteadier, .choose(_, let answer)):
      let told = PlanCommand.told(
        question: PlanQuestion.wantsMore.rawValue, answers: [answer == "more" ? "yes" : "no"])
      return [.send(.plan(told)), .close]
    case (.askCoffee, .choose(_, let answer)): return tell(.coffee, answer, page)
    case (.askWakes, .choose(_, let answer)): return tell(.wakes, answer, page)
    case (.askOutside, .choose(_, let answer)): return tell(.outside, answer, page)
    case (.askAsFar, .tap("wake-up")):
      return [tell(.asFarAsItGoes, "wakeUp"), .go(.alarmTime)]
    case (.askAsFar, .tap("keep")): return [tell(.asFarAsItGoes, "keep"), .close]
    case (.askKept, .tap("monthly")): return [tell(.keptEightWeeks, "monthly"), .close]
    case (.askKept, .tap("sundays")): return [tell(.keptEightWeeks, "weekly"), .close]
    case (.askKept, .tap("not-really")):
      return [tell(.keptEightWeeks, "notReally"), .go(.notWorking)]
    case (.askLeaving, .tap("weekdays")):
      state.wheel = nil
      return [.go(.leavingWeekdays)]
    case (.askLeaving, .tap("weekends")):
      state.wheel = nil
      return [.go(.leavingWeekends)]
    case (.askLeaving, .tap("save")): return keep(state.leaving)
    case (.askLeaving, .tap("differs")):
      state.leaving = LeavingKept()
      state.leaving.differsEveryDay = true
      return keep(state.leaving)
    case (.leavingWeekdays, .time(_, let time)), (.leavingWeekends, .time(_, let time)):
      state.wheel = time
      return []
    case (.leavingWeekdays, .tap("done")):
      state.leaving.weekday = state.wheel ?? state.leaving.weekday ?? now.plan?.line(.unlock)?.time
      state.leaving.differsEveryDay = false
      return [.back]
    case (.leavingWeekends, .tap("done")):
      state.leaving.weekend = state.wheel ?? state.leaving.weekend ?? now.plan?.line(.unlock)?.time
      state.leaving.differsEveryDay = false
      return [.back]
    case (.leavingWeekdays, .tap("none")):
      state.leaving.weekday = nil
      return [.back]
    case (.leavingWeekends, .tap("none")):
      state.leaving.weekend = nil
      return [.back]
    case (.askLeaveOpen, .tap("yes")):
      return learned(now.facts.value(.leaveOpen, at: now.now)?.yes, page)
    case (.askFewerNights, .tap("yes")):
      return learned(now.facts.value(.fewerNights, at: now.now)?.yes, page)
    case (.askLeaveOpen, .tap("keep")), (.askFewerNights, .tap("keep")):
      return [.send(.answer(message: page.rawValue, .no)), .close]
    case (.offer, .tap("accept")): return answer(true, now)
    case (.offer, .tap("keep")): return answer(false, now)
    case (.offer, .tap("skip")): return isLateEvent(now) ? skip(now) : []
    default: return []
    }
  }

  /// Carries the change that came with the question, so no page makes one up.
  private static func learned(_ change: LockCommand?, _ page: PageID) -> [PageStep] {
    guard let change else { return [.close] }
    return [.send(.lock(change)), .send(.answer(message: page.rawValue, .yes)), .close]
  }

  private static func answer(_ yes: Bool, _ now: Snapshot) -> [PageStep] {
    // A page left open past the lock changes nothing: what was asked was about before it.
    guard let offer = now.offer, !now.situation.contains(.healthCaution), !now.lock.isNight
    else { return [.close] }
    return [.send(.plan(.answer(offer.id, yes: yes))), .close]
  }

  private static func skip(_ now: Snapshot) -> [PageStep] {
    let said = answer(false, now)
    return said.count > 1 ? [.send(.lock(.skipTonight))] + said : said
  }

  private static func tell(_ question: PlanQuestion, _ answer: String) -> PageStep {
    .send(.plan(.told(question: question.rawValue, answers: [answer])))
  }

  /// The plan hears the answer, and the messages hear that it needn't be asked again.
  private static func tell(_ question: PlanQuestion, _ answer: String, _ page: PageID)
    -> [PageStep]
  {
    [tell(question, answer), .send(.answer(message: page.rawValue, .yes)), .close]
  }

  /// The messages count this, and wait before they ask anything again.
  private static func notNow(_ page: PageID) -> [PageStep] {
    switch page {
    case .askCoffee, .askWakes, .askOutside, .askLeaving, .moreOrSteadier:
      [.send(.answer(message: page.rawValue, .notNow))]
    default: []
    }
  }

  private static func keep(_ kept: LeavingKept) -> [PageStep] {
    let own = (try? OwnCommand(OwnState.leavingPart, kept)).map { [PageStep.send(.own($0))] }
    return (own ?? []) + [.send(.answer(message: PageID.askLeaving.rawValue, .yes)), .close]
  }
}
