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
    return Page(
      .foundTimes, .list, wayOut: .back, step: step(4), title: title, lead: lead,
      parts: times(found, lock, steps: false),
      main: PageButton("use-found", shared.useTheseTimes, .main),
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
    var parts = pair("", draft.week) + [differ(words.weekendsDiffer)]
    if let lock = typedLocks(Draft(week: draft.week), state, now) {
      parts.append(.note(note(lock.week.lock, for: draft.week)))
    }
    return Page(
      .typeTimes, .list, wayOut: .back, step: step(state.kept.answered ? 4 : 2),
      title: words.whenDoYouSleep, lead: words.roughIsFine, parts: parts,
      main: PageButton("use", shared.useTheseTimes, .main))
  }

  static func weekendTimes(_ state: State, _ now: Snapshot) -> Page {
    if state.leavesSleepAlone { return lockTimes(.weekendTimes, state, now) }
    var draft = draft(state, now)
    draft.weekend = draft.weekend ?? weekend(after: draft.week)
    return Page(
      .weekendTimes, .list, wayOut: .back, step: step(4), title: words.usualTimes,
      parts: times(draft, typedLocks(draft, state, now)),
      main: PageButton("use-both", shared.useTheseTimes, .main),
      others: [PageButton("same", words.sameEveryDay, .outline)])
  }

  static func intoBed(_ state: State, _ now: Snapshot) -> Page {
    let bed = bed(state, now)
    let lock = locks(for: draft(state, now), bed: bed, now)
    var parts: [Part] = [.steppers([stepper("bed", words.intoBed, Phrase(Format.time(bed)))])]
    if let weekend = lock.weekend, weekend.lock != lock.week.lock {
      parts += [
        .heading(words.weeknights), .note(words.locks(lock.week.lock)),
        .heading(words.weekend), .note(words.locks(weekend.lock)),
      ]
    }
    return Page(
      .intoBed, .above, wayOut: .back, step: step(4), title: words.whenIntoBed,
      lead: parts.count == 1 ? words.locksBeforeThat(by: Numbers.lockBefore) : nil, parts: parts,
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

  /// Nil for someone whose lock is counted back from getting into bed, until they've said when.
  private static func typedLocks(_ times: Draft, _ state: State, _ now: Snapshot) -> LockTimes? {
    state.thinks && state.kept.bed == nil
      ? nil : locks(for: times, bed: countsFromBed(state), now)
  }

  /// Their times, and when apps lock. How long before is said only of a day it's true for.
  private static func times(_ times: Draft, _ lock: LockTimes?, steps: Bool = true) -> [Part] {
    let week = pair("", times.week, steps: steps)
    let first = (lock?.week.lock).map { [Part.note(note($0, for: times.week))] } ?? []
    guard let weekend = times.weekend else { return week + first }
    let ends = pair("weekend-", weekend, steps: steps)
    let weekendLock = lock?.weekend?.lock ?? lock?.week.lock
    let last = weekendLock.map { [Part.note(note($0, for: weekend))] } ?? []
    var parts = [Part.heading(words.weeknights)] + week
    if let lock, let weekendLock, isBefore(lock.week.lock, times.week),
      isBefore(weekendLock, weekend)
    {
      parts += [.heading(words.weekend)] + ends
      return parts + [.note(words.locksBefore(by: Numbers.lockBefore))]
    }
    parts += first + [.heading(words.weekend)]
    return parts + ends + last
  }

  private static func isBefore(_ lock: TimeOfDay, _ times: SleepTimes) -> Bool {
    lock == times.asleep.adding(-Numbers.lockBefore)
  }

  private static func note(_ lock: TimeOfDay, for times: SleepTimes) -> Phrase {
    isBefore(lock, times) ? words.locksBefore(lock, by: Numbers.lockBefore) : words.locks(lock)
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
