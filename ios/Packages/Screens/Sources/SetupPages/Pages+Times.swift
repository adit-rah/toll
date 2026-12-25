import Promises
import Words

extension Setup {
  static var sleepTimes: Page {
    Page(
      .sleepTimes, .above, wayOut: .back, step: step(2), title: words.whenDoYouSleep,
      lead: words.healthFillsIn, main: PageButton("health", words.useHealth, .main),
      others: [PageButton("type", words.enterTimes, .outline)])
  }

  static func foundTimes(_ state: State, _ now: Snapshot) -> Page {
    guard !state.leavesSleepAlone, let found = found(now), let plan = now.plan,
      let lock = LockTimes(plan)
    else { return nothingFound(.foundTimes, step: 4) }
    var title = words.usuallySleep
    var lead = words.fromHealth(nights: 0)
    switch plan.from {
    case .sleep(let nights): lead = words.fromHealth(nights: nights)
    case .steps: (title, lead) = (words.probablySleep, words.fromSteps)
    case .typed: return nothingFound(.foundTimes, step: 4)
    }
    var parts = pair("", found.week, steps: false)
    var note = words.locksBefore(lock.week.lock, by: Numbers.lockBefore)
    if let weekend = found.weekend {
      parts =
        [.heading(words.weeknights)] + parts + [.heading(words.weekend)]
        + pair("weekend-", weekend, steps: false)
      note = words.locksBefore(by: Numbers.lockBefore)
    }
    return Page(
      .foundTimes, .list, wayOut: .back, step: step(4), title: title, lead: lead,
      parts: parts + [.note(note)], main: PageButton("use-found", shared.useTheseTimes, .main),
      others: [PageButton("change", shared.changeTheTimes, .outline)])
  }

  /// There were times a moment ago, or a link opened this without any.
  static func nothingFound(_ id: PageID, step number: Int) -> Page {
    Page(
      id, .list, wayOut: .back, step: step(number), title: words.whenDoYouSleep,
      main: PageButton("type", words.enterTimes, .main))
  }

  static func typeTimes(_ state: State, _ now: Snapshot) -> Page {
    if state.leavesSleepAlone { return lockTimes(.typeTimes, state, now) }
    let draft = draft(state, now)
    var parts = pair("", draft.week)
    parts.append(differ(words.weekendsDiffer))
    // Counted back from getting into bed, which the page after this one says.
    if !(state.thinks && state.kept.bed != nil) {
      let lock = lock(for: draft.week, state)
      parts.append(.note(words.locksBefore(lock, by: Numbers.lockBefore)))
    }
    return Page(
      .typeTimes, .list, wayOut: .back, step: step(state.kept.answered ? 4 : 2),
      title: words.whenDoYouSleep, lead: words.roughIsFine, parts: parts,
      main: PageButton("use", shared.useTheseTimes, .main))
  }

  static func weekendTimes(_ state: State, _ now: Snapshot) -> Page {
    if state.leavesSleepAlone { return lockTimes(.weekendTimes, state, now) }
    let draft = draft(state, now)
    let weekend = draft.weekend ?? weekend(after: draft.week)
    return Page(
      .weekendTimes, .list, wayOut: .back, step: step(4), title: words.usualTimes,
      parts: [.heading(words.weeknights)] + pair("", draft.week)
        + [.heading(words.weekend)] + pair("weekend-", weekend)
        + [.note(words.locksBefore(by: Numbers.lockBefore))],
      main: PageButton("use-both", shared.useTheseTimes, .main),
      others: [PageButton("same", words.sameEveryDay, .outline)])
  }

  static func intoBed(_ state: State, _ now: Snapshot) -> Page {
    let bed = Format.time(bed(state, now))
    return Page(
      .intoBed, .above, wayOut: .back, step: step(4), title: words.whenIntoBed,
      lead: words.locksBeforeThat(by: Numbers.lockBefore),
      parts: [.steppers([stepper("bed", words.intoBed, Phrase(bed))])],
      main: PageButton("bed-set", shared.continueOn, .main))
  }

  /// Also what the two pages above become for someone whose sleep times stay hidden.
  static func lockTimes(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let draft = draft(state, now)
    func pair(_ id: String, _ times: SleepTimes) -> Part {
      let lock = times.asleep.adding(-Numbers.lockBefore)
      return .steppers([
        stepper(id + "asleep", words.lock, Phrase(Format.time(lock))),
        stepper(id + "awake", words.unlock, Phrase(Format.time(times.awake))),
      ])
    }
    var parts = [pair("", draft.week)]
    if let weekend = draft.weekend {
      parts =
        [.heading(words.weeknights)] + parts + [.heading(words.weekend), pair("weekend-", weekend)]
    } else {
      parts.append(differ(words.lockWeekendsDiffer))
    }
    return Page(
      id, .list, wayOut: .back, step: step(4), title: words.whenToLock, parts: parts,
      main: PageButton("use", shared.useTheseTimes, .main),
      others: draft.weekend == nil ? [] : [PageButton("same", words.sameEveryDay, .outline)])
  }

  static var daySleep: Page {
    Page(
      .daySleep, .list, wayOut: .back, step: step(4), title: words.sleepsInDay,
      parts: [
        .choices(
          id: "day", [Choice("yes", shared.yes), Choice("no", shared.no)], chosen: [], many: false)
      ])
  }

  private static func differ(_ words: Phrase) -> Part {
    .choices(id: "weekends", [Choice("differ", words)], chosen: [], many: false)
  }

  private static func pair(_ id: String, _ times: SleepTimes, steps: Bool = true) -> [Part] {
    [
      .steppers([
        stepper(
          id + "asleep", shared.fallAsleep, Phrase(Format.time(times.asleep)), steps: steps),
        stepper(id + "awake", shared.wakeUp, Phrase(Format.time(times.awake)), steps: steps),
      ])
    ]
  }

  private static func stepper(_ id: String, _ name: Phrase, _ value: Phrase, steps: Bool = true)
    -> Stepper
  {
    Stepper(id, name, value, less: words.earlier, more: words.later, steps: steps)
  }
}
