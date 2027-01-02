import Foundation
import Pages
import Promises
import Words

extension Setup {
  /// "Choose apps" has iPhone ask for Screen Time, and after a yes its list opens by itself.
  static func whichApps(_ state: State, _ now: Snapshot) -> Page {
    let mayAsk = now.allowed[.screenTime] == true
    let has = canLock(now)
    let choose = PageButton(
      "choose", has ? words.chooseOthers : shared.chooseApps, has ? .quiet : .main)
    let goOn = PageButton("no-lock", words.withoutLocking, .quiet)
    return Page(
      .whichApps, .view, wayOut: .back, step: step(3, state), title: words.whichApps,
      lead: words.canStillUnlock,
      parts: [.words(words.leaveOut)]
        + (has
          ? [] : mayAsk ? [.done(words.screenTimeIsOn)] : [.note(words.asksFirst)]),
      main: has ? PageButton("keep-apps", words.keepApps(now.lock.apps), .main) : choose,
      others: has ? [choose] : state.listCameToNothing ? [goOn] : [],
      evening: state.hour(3))
  }

  static func noAccess(_ state: State) -> Page {
    Page(
      .noAccess, .view, wayOut: .back, step: step(3, state), title: words.cantLockYet,
      lead: words.turnOnScreenTime, main: PageButton("choose", words.turnOnAccess, .main),
      others: [PageButton("no-lock", words.withoutLocking, .quiet)], evening: state.hour(3))
  }

  /// Whether anything would lock once they start.
  static func canLock(_ now: Snapshot) -> Bool { inTheWay(now) == nil }

  static func willLock(_ state: State, _ now: Snapshot) -> Bool {
    state.isAgain && state.kept.choosesApps || canLock(now)
  }

  /// What would still keep apps from locking after they start. Starting ends the pause that setting up
  /// holds the lock with, and gives it times.
  static func inTheWay(_ now: Snapshot) -> LockOutlook.Why? {
    if case .wontLock(let why) = now.lock.outlook {
      switch why {
      case .accessOff, .appsGone, .timersRefused, .noApps, .cantTell: return why
      case .paused, .away, .skipped, .noTimes: break
      }
    }
    return now.lock.apps > 0 ? nil : .noApps
  }

  /// Whether the pages about times may say when apps will lock. Before anyone has been asked for
  /// their apps it's what setup leads to, and after that it has to be so.
  static func maySayLocks(_ state: State, _ now: Snapshot) -> Bool {
    if isOff(now) { return false }
    return state.kept.sawApps ? willLock(state, now) : now.allowed[.screenTime] != false
  }

  /// They had a lock, and none comes tonight.
  static func isOff(_ now: Snapshot) -> Bool {
    switch now.lock.state {
    case .broken, .skipped, .away: true
    case .paused: !isBeforeTheFirst(now)
    default: false
    }
  }

  /// Setting up holds the first lock with a pause until "Start".
  private static func isBeforeTheFirst(_ now: Snapshot) -> Bool {
    switch now.lock.state {
    case .notSetUp, .paused(.chosen, until: nil): true
    default: false
    }
  }

  /// Why nothing will lock, and what puts it right when that can be done here.
  static func nothingLocks(_ why: LockOutlook.Why) -> [Part] {
    let choose = Part.button(PageButton("choose", shared.chooseApps, .quiet))
    func says(_ detail: Phrase, _ then: [Part] = []) -> [Part] {
      [.heading(words.nothingLocks), .words(detail)] + then
    }
    return switch why {
    case .accessOff:
      says(
        words.turnOnScreenTime, [.button(PageButton("choose", words.turnOnAccess, .quiet))])
    case .appsGone: says(words.chooseAgain, [choose])
    case .timersRefused: says(words.timesRefused)
    case .cantTell: says(words.cannotRead)
    default: says(words.noApps, [choose])
    }
  }

  static func firstPlan(_ state: State, _ now: Snapshot) -> Page {
    if !hears(now), let times = LockTimes(now) { return onlyTheLock(times, state, now) }
    guard let plan = now.plan, let times = LockTimes(now) else {
      return nothingFound(.firstPlan, step: 5, state, now)
    }
    let around = around(plan, state, times, now)
    let list: [Part] = around.isEmpty ? [] : [.heading(words.yourDay), .rows(around)]
    if let why = inTheWay(now) {
      return Page(
        .firstPlan, .list, wayOut: .back, step: step(5, state), title: words.yourPlan,
        lead: words.changeLater,
        parts: nothingLocks(why) + list,
        main: PageButton("start", words.startWithoutLocking, .main), pinsMain: true,
        evening: state.hour(5))
    }
    return Page(
      .firstPlan, .list, wayOut: .back, step: step(5, state), title: words.yourPlan,
      parts: whenItLocks(times, now, from: whereFrom(times, state, now)) + list,
      main: PageButton("start", words.startTonight, .main), pinsMain: true,
      evening: state.hour(5))
  }

  /// What the two times were counted from, where that's so.
  private static func whereFrom(_ times: LockTimes, _ state: State, _ now: Snapshot) -> Phrase? {
    guard !state.choosesLock else { return nil }
    let sleep = draft(state, now).week
    guard times.week.unlock == sleep.awake else { return nil }
    let before = Numbers.lockBefore
    if let bed = countsFromBed(state) {
      return times.week.lock == bed.adding(-before) ? words.fromBed(before) : nil
    }
    return times.week.lock == sleep.asleep.adding(-before) ? words.fromSleep(before) : nil
  }

  static func whenItLocks(
    _ times: LockTimes, _ now: Snapshot, apps: Phrase? = nil, from: Phrase? = nil
  ) -> [Part] {
    let isOff = isOff(now)
    let apps = apps ?? (isOff ? words.usualLockTimes : shared.appsLock(now.lock.apps))
    let detail = isOff ? nil : from ?? words.canStillUnlock
    // Once there's a lock, a padlock would say apps are locked now.
    let locked = isBeforeTheFirst(now)
    if let each = times.byDay {
      let rows = evenings(now).map { day in
        Row("night-\(day)", words.evening(day), end: .nothing(each.byWeekday[day].map(words.range)))
      }
      let change = Row("times", apps, detail: detail, locked: locked)
      return [.rows([change]), .rows(rows)]
    }
    let lock = Part.bigTime(
      above: apps, value: words.range(times.week), below: detail, locked: locked, opens: "times")
    guard let weekend = times.weekend else { return [lock] }
    return [
      lock,
      .bigTime(
        above: words.weekend, value: words.range(weekend), below: nil, locked: locked, opens: nil),
    ]
  }

  /// Every line but the lock, from waking, each with its switch. The plan says which are on. One that's
  /// off stays where it was, with its time while that's known.
  private static func around(_ plan: Plan, _ state: State, _ times: LockTimes, _ now: Snapshot)
    -> [Row]
  {
    let hasLock = canLock(now) && !isOff(now)
    let on = plan.lines.filter { $0.kind != .lock && $0.kind != .unlock }
    // A reminder iPhone has refused can't be turned on here.
    let cantRemind = now.allowed[.notifications] == false
    let off = plan.leftOut.filter {
      $0.why == .theyRemovedIt && !($0.kind == .reminder && cantRemind)
    }.map { out in
      state.off.first { $0.kind == out.kind } ?? PlanLine(out.kind, at: nil, reason: .theyChose)
    }
    let all = places(on.map { ($0, true) } + off.map { ($0, false) }, times.week.unlock)
    let asleep = state.leavesSleepAlone ? nil : draft(state, now).week.asleep
    return all.map { line, isOn in
      Row(
        // Each night has its own, and this is one of them.
        line.kind.rawValue,
        time: times.byDay == nil ? line.time.map { Phrase(Format.time($0)) } : nil,
        line.kind == .goOutside && now.facts.value(.opensCurtains, at: now.now) == true
          ? words.openTheCurtains : words.name(of: line.kind),
        detail: words.why(
          line, hasLock: hasLock, asleep: asleep, because: Set(state.kept.keepsUp)),
        end: .toggle(isOn))
    }
  }

  /// In the order of the day. A line with no time follows the one it always follows.
  private static func places(_ lines: [(line: PlanLine, isOn: Bool)], _ unlock: TimeOfDay)
    -> [(line: PlanLine, isOn: Bool)]
  {
    var last = 0
    let placed = PlanLineKind.allCases.compactMap { kind in
      lines.first { $0.line.kind == kind }.map { one in
        let isMorning = kind == .alarm || kind == .goOutside
        if let time = one.line.time {
          last = unlock.minutes(to: time)
          if !isMorning, last < 0 { last += 1440 }
        }
        return (one: one, at: last)
      }
    }
    return placed.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }
      .map(\.element.one)
  }

  static func pastLock(_ state: State, _ now: Snapshot) -> Page {
    guard let times = state.isAgain ? locksAgain(state, now) : LockTimes(now) else {
      return nothingFound(.pastLock, step: 5, state, now)
    }
    guard willLock(state, now), let on = times.on(now), let next = times.next(now) else {
      let start = canLock(now) ? words.startTonight : words.startWithoutLocking
      return Page(
        .pastLock, .view, wayOut: .back, title: words.yourPlan,
        main: PageButton("start", start, .main), evening: state.hour(5))
    }
    let tomorrow = words.start(startMoment(next.lock, now))
    let past = words.pastLock(now.clock(on.lock), usual: isOff(now))
    guard mayLockNow(on, now), canLockNow(state, now) else {
      return Page(
        .pastLock, .view, wayOut: .back, title: past,
        main: PageButton("tomorrow", tomorrow, .main), evening: state.hour(5))
    }
    return Page(
      .pastLock, .view, wayOut: .back, title: words.nowOrTomorrow, lead: past,
      main: PageButton("lock-now", words.lockNow(until: now.clock(on.unlock)), .main),
      others: [PageButton("tomorrow", tomorrow, .quiet)], evening: state.hour(5))
  }

  /// With the day unless it's today, also for a time tomorrow morning. Midnight ends today.
  static func startMoment(_ lock: Date, _ now: Snapshot) -> String {
    let time = now.clock(lock)
    let isMidnight = time == TimeOfDay(0)
    let day = Format.day(
      isMidnight ? lock.addingTimeInterval(-3600) : lock, now: now.now, in: now.calendar)
    return day == "today" ? Format.time(time) : "\(day) at \(Format.time(time))"
  }

  /// Apps they're still to choose can't lock at once, and a lock that has begun without them, because
  /// they're somewhere else, takes no other tonight.
  static func canLockNow(_ state: State, _ now: Snapshot) -> Bool {
    canLock(now) && now.lock.state != .away && !(state.isAgain && state.kept.choosesApps)
  }

  static func mayLockNow(_ on: Span, _ now: Snapshot) -> Bool {
    on.unlock.timeIntervalSince(now.now) >= Double(Numbers.lockNowNeeds * 60)
  }
}
