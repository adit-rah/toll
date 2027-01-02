import Pages
import Promises
import Words

extension Setup {
  static func foundTimes(_ state: State, _ now: Snapshot) -> Page {
    guard !state.leavesSleepAlone, let found = found(now), let plan = now.plan,
      let lock = state.isAgain ? LockTimes(now) : LockTimes(plan)
    else { return nothingFound(.foundTimes, step: 2, state, now) }
    var title = words.usuallySleep
    var lead = words.fromHealth(nights: 0)
    switch plan.from {
    case .sleep(let nights): lead = words.fromHealth(nights: nights)
    case .steps: (title, lead) = (words.probablySleep, words.fromSteps)
    case .typed: return nothingFound(.foundTimes, step: 2, state, now)
    }
    return Page(
      .foundTimes, .view, wayOut: .back, step: step(2, state), title: title, lead: lead,
      parts: nights(found, maySayLocks(state, now) ? lock : nil, now),
      main: PageButton("use-found", shared.useTheseTimes, .main),
      others: [PageButton("change", shared.changeTheTimes, .quiet)], evening: state.hour(2))
  }

  /// What the app does for them comes first, and doing it themselves is as good.
  static func askTimes(_ state: State, _ now: Snapshot) -> Page {
    let isEmpty = now.allowed[.health] != nil && found(now) == nil
    if state.choosesLock || isEmpty { return nothingFound(.askTimes, step: 2, state, now) }
    return fromHealth(.askTimes, step: 2, state)
  }

  private static func fromHealth(_ id: PageID, step number: Int, _ state: State) -> Page {
    Page(
      id, .view, wayOut: .back, step: step(number, state), title: words.whenDoYouSleep,
      lead: words.healthCanFill, main: PageButton("health", words.useHealth, .main),
      others: [PageButton("type", words.setItMyself, .quiet)], evening: state.hour(number))
  }

  /// There were times a moment ago, or a link opened this without any. It asks as the first time, and
  /// about Apple Health only if they haven't answered that. Whoever sets the lock's own times is asked
  /// for those, and never about their sleep.
  static func nothingFound(_ id: PageID, step number: Int, _ state: State, _ now: Snapshot) -> Page
  {
    if state.choosesLock {
      return Page(
        id, .view, wayOut: .back, step: step(number, state), title: words.whenToLock,
        main: PageButton("times", shared.continueOn, .main), evening: state.hour(number))
    }
    if now.allowed[.health] == nil { return fromHealth(id, step: number, state) }
    return Page(
      id, .view, wayOut: .back, step: step(number, state), title: words.whenDoYouSleep,
      lead: words.roughAfterHealth,
      main: PageButton("type", words.enterTimes, .main), evening: state.hour(number))
  }

  static func typeTimes(_ state: State, _ now: Snapshot) -> Page {
    if state.choosesLock { return lockPage(.typeTimes, state, now) }
    let draft = draft(state, now)
    var parts: [Part] = [.steppers(sides("", draft.week)), differ(words.weekendsDiffer)]
    if let lock = typedLocks(Draft(week: draft.week), state, now) {
      parts.append(.factLine(note(lock.week.lock, for: draft.week)))
    }
    let health = PageButton("health", words.useHealth, .quiet)
    return Page(
      .typeTimes, .view, wayOut: .back, step: step(2, state), title: words.whenDoYouSleep,
      lead: whyTheseTimes(state, now),
      parts: parts,
      main: PageButton("use", shared.useTheseTimes, .main),
      others: state.isAgain && now.allowed[.health] == nil ? [health] : [],
      evening: state.hour(2))
  }

  /// Nobody said the times the page starts from, so it says what they are. Someone who tapped "Use Apple
  /// Health" is told why they're asked all the same.
  private static func whyTheseTimes(_ state: State, _ now: Snapshot) -> Phrase? {
    guard !state.isAgain, !state.isOnItsOwn, state.kept.week == nil, found(now) == nil else {
      return nil
    }
    return now.allowed[.health] == nil ? words.examples : words.examplesAfterHealth
  }

  static func weekendTimes(_ state: State, _ now: Snapshot) -> Page {
    if state.choosesLock { return lockPage(.weekendTimes, state, now) }
    var draft = draft(state, now)
    draft.weekend = draft.weekend ?? weekend(after: draft.week)
    return Page(
      .weekendTimes, .view, wayOut: .back, step: step(2, state), title: words.usualTimes,
      parts: times(draft, typedLocks(draft, state, now), bothTimes: true),
      main: PageButton("use-both", shared.useTheseTimes, .main),
      others: [PageButton("same", words.sameEveryDay, .quiet)], evening: state.hour(2))
  }

  static func intoBed(_ state: State, _ now: Snapshot) -> Page {
    let bed = bed(state, now)
    let times = draft(state, now)
    let lock =
      (state.isAgain ? locksAgain(state, now, typing: times, bed: bed) : nil)
      ?? locks(for: times, bed: bed, now)
    let isBefore = lock.week.lock == bed.adding(-Numbers.lockBefore)
    var parts: [Part] = [
      .steppers([
        stepper("bed", words.intoBed, Phrase(Format.time(bed)), \.asleep, of: inBed(state, now))
      ])
    ]
    let says = maySayLocks(state, now)
    if says, let weekend = lock.weekend, weekend.lock != lock.week.lock {
      parts += [
        .heading(words.weeknights), .note(words.locks(lock.week.lock)),
        .heading(words.weekend), .note(words.locks(weekend.lock)),
      ]
    }
    return Page(
      .intoBed, .view, wayOut: .back, step: step(2, state), title: words.whenIntoBed,
      lead: says && isBefore && parts.count == 1
        ? words.locksBefore(lock.week.lock, by: Numbers.lockBefore) : nil,
      parts: parts,
      main: PageButton("bed-set", shared.continueOn, .main), evening: state.hour(2))
  }

  static func daySleep(_ state: State, _ now: Snapshot) -> Page {
    Page(
      .daySleep, .view, wayOut: .back, step: step(3, state), title: shared.sleepInDayQuestion,
      // Why they're asked: the time the lock would start.
      lead: oneDayLockTime(state, now).map(words.wouldLockAt),
      parts: [
        .button(PageButton("day-yes", shared.yes, .quiet)),
        .button(PageButton("day-no", shared.no, .quiet)),
      ], evening: state.hour(3))
  }

  /// Nil for someone whose lock is counted back from getting into bed, until they've said when.
  private static func typedLocks(_ times: Draft, _ state: State, _ now: Snapshot) -> LockTimes? {
    if !maySayLocks(state, now) || state.thinks && state.kept.bed == nil { return nil }
    if state.isAgain { return locksAgain(state, now, typing: times) }
    return locks(for: times, bed: countsFromBed(state), now)
  }

  /// The chart has the weeknights' two times at its ends, so they aren't shown again under it.
  private static func nights(_ found: Draft, _ lock: LockTimes?, _ now: Snapshot) -> [Part] {
    let chart = foundChart(found.week, now)
    let all = times(found, lock, steps: false)
    guard !chart.isEmpty, found.weekend == nil else { return chart + all }
    return chart + all.filter { if case .steppers = $0 { false } else { true } }
  }

  /// Their times, and when apps lock. How long before is said only of a day it's true for.
  private static func times(
    _ times: Draft, _ lock: LockTimes?, steps: Bool = true, bothTimes: Bool = false
  ) -> [Part] {
    let week = pair("", times.week, steps: steps)
    // Where weekends are chosen, each half says both of what the lock will do.
    func said(_ pair: LockTimes.Pair, _ times: SleepTimes) -> Part {
      bothTimes
        ? .note(words.locksAndUnlocks(pair.lock, pair.unlock))
        : .factLine(note(pair.lock, for: times))
    }
    let first = (lock?.week).map { [said($0, times.week)] } ?? []
    guard let weekend = times.weekend else { return week + first }
    let ends = pair("weekend-", weekend, steps: steps)
    let weekendPair = lock?.weekend ?? lock?.week
    let weekendLock = weekendPair?.lock
    let last = weekendPair.map { [said($0, weekend)] } ?? []
    var parts = [Part.heading(words.weeknights)] + week
    if !bothTimes, let lock, let weekendLock, isBefore(lock.week.lock, times.week),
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
    isBefore(lock, times)
      ? words.locksBeforeSleep(lock, by: Numbers.lockBefore) : words.locks(lock)
  }

  static func differ(_ words: Phrase) -> Part {
    .rows([Row("weekends", words)])
  }

  private static func pair(_ id: String, _ times: SleepTimes, steps: Bool = true) -> [Part] {
    [.steppers(sides(id, times, steps: steps))]
  }

  private static func sides(_ id: String, _ times: SleepTimes, steps: Bool = true) -> [Stepper] {
    [
      stepper(
        id + "asleep", shared.fallAsleep, Phrase(Format.time(times.asleep)), \.asleep, of: times,
        steps: steps),
      stepper(
        id + "awake", shared.wakeUp, Phrase(Format.time(times.awake)), \.awake, of: times,
        steps: steps),
    ]
  }

  /// `times` is what the lock's limits are held to, and `side` the end of it that this one moves.
  static func stepper(
    _ id: String, _ name: Phrase, _ value: Phrase, _ side: WritableKeyPath<SleepTimes, TimeOfDay>,
    of times: SleepTimes, steps: Bool = true
  ) -> Stepper {
    let canLess = times.moving(side, by: -Numbers.step) != nil
    let canMore = times.moving(side, by: Numbers.step) != nil
    return Stepper(
      id, name, value, less: words.earlier, more: words.later, steps: steps, canLess: canLess,
      canMore: canMore, why: steps ? shared.limit(canLess: canLess, canMore: canMore) : nil)
  }
}
