import Foundation
import Pages
import Promises
import Words

extension Setup {
  /// "Continue" asks for Screen Time. The list opens only from "Choose apps".
  static func whichApps(_ now: Snapshot) -> Page {
    let mayAsk = now.allowed[.screenTime] == true
    return Page(
      .whichApps, .above, wayOut: .back, step: step(5), title: words.whichApps,
      lead: words.leaveOut,
      // So the first tap is seen to have worked.
      parts: [.note(mayAsk ? words.screenTimeIsOn : words.needsScreenTime)],
      main: PageButton("choose", mayAsk ? shared.chooseApps : shared.continueOn, .main))
  }

  static var noAccess: Page {
    Page(
      .noAccess, .above, wayOut: .back, step: step(5), title: words.cantLockYet,
      lead: words.turnOnScreenTime, main: PageButton("choose", words.turnOnAccess, .main),
      others: [PageButton("no-lock", words.withoutLocking)])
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
    let choose = Part.button(PageButton("choose", shared.chooseApps, .outline))
    return switch why {
    case .accessOff:
      [
        .card(Card(title: words.nothingLocks, detail: words.turnOnScreenTime)),
        .button(PageButton("choose", words.turnOnAccess, .outline)),
      ]
    case .appsGone: [.card(Card(title: words.nothingLocks, detail: words.chooseAgain)), choose]
    case .timersRefused: [.card(Card(title: words.nothingLocks, detail: words.timesRefused))]
    case .cantTell: [.card(Card(title: words.nothingLocks, detail: words.cannotRead))]
    default: [.card(Card(title: words.nothingLocks, detail: words.noApps)), choose]
    }
  }

  static func firstPlan(_ state: State, _ now: Snapshot) -> Page {
    if !hears(now), let times = LockTimes(now) { return onlyTheLock(times, now) }
    guard let plan = now.plan, let times = LockTimes(now) else {
      return nothingFound(.firstPlan, step: 6, state, now)
    }
    let around = around(plan, state, times, now)
    let list: [Part] = around.isEmpty ? [] : [.heading(words.aroundIt), .rows(around)]
    if let why = inTheWay(now) {
      return Page(
        .firstPlan, .list, wayOut: .back, step: step(6), title: words.yourPlan,
        lead: words.changeLater,
        parts: nothingLocks(why) + list, main: PageButton("start", words.startWithoutLocking, .main)
      )
    }
    return Page(
      .firstPlan, .list, wayOut: .back, step: step(6), title: words.yourPlan,
      parts: whenItLocks(times, now) + list,
      main: PageButton("start", words.startTonight, .main),
      others: [PageButton("how-sleep-works", shared.howSleepWorks)])
  }

  static func whenItLocks(_ times: LockTimes, _ now: Snapshot, apps: Phrase? = nil) -> [Part] {
    let isOff = isOff(now)
    let apps = apps ?? (isOff ? words.usualLockTimes : shared.appsLock(now.lock.apps))
    let detail = isOff ? nil : words.canStillUnlock
    // Once there's a lock, a padlock would say apps are locked now.
    let locked = isBeforeTheFirst(now)
    if let each = times.byDay {
      let rows = evenings(now).map { day in
        Row("night-\(day)", words.evening(day), end: .nothing(each.byWeekday[day].map(words.range)))
      }
      let card = Card(title: apps, detail: detail, locked: locked, opens: "times")
      return [.card(card), .rows(rows)]
    }
    let card = Card(
      label: apps, title: words.range(times.week), detail: detail, locked: locked,
      opens: "times")
    guard let weekend = times.weekend else { return [.card(card)] }
    return [
      .card(card), .card(Card(label: words.weekend, title: words.range(weekend), locked: locked)),
    ]
  }

  /// Every line but the lock, from waking, each with its switch. The plan says which are on. One that's
  /// off stays where it was, with its time while that's known.
  private static func around(_ plan: Plan, _ state: State, _ times: LockTimes, _ now: Snapshot)
    -> [Row]
  {
    let hasLock = canLock(now) && !isOff(now)
    let on = plan.lines.filter { $0.kind != .lock && $0.kind != .unlock }
    let off = plan.leftOut.filter { $0.why == .theyRemovedIt }.map { out in
      state.off.first { $0.kind == out.kind } ?? PlanLine(out.kind, at: nil, reason: .theyChose)
    }
    let all = places(on.map { ($0, true) } + off.map { ($0, false) }, times.week.unlock)
    return all.map { line, isOn in
      Row(
        // Each night has its own, and this is one of them.
        line.kind.rawValue,
        time: times.byDay == nil ? line.time.map { Phrase(Format.time($0)) } : nil,
        line.kind == .goOutside && now.facts.value(.opensCurtains, at: now.now) == true
          ? words.openTheCurtains : words.name(of: line.kind),
        detail: words.why(line, hasLock: hasLock), end: .toggle(isOn))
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
      return nothingFound(.pastLock, step: 6, state, now)
    }
    guard willLock(state, now), let on = times.on(now), let next = times.next(now) else {
      let start = canLock(now) ? words.startTonight : words.startWithoutLocking
      return Page(
        .pastLock, .above, wayOut: .back, title: words.yourPlan,
        main: PageButton("start", start, .main))
    }
    let tomorrow = words.start(startMoment(next.lock, now))
    let past = words.pastLock(now.clock(on.lock), usual: isOff(now))
    guard mayLockNow(on, now), canLockNow(state, now) else {
      return Page(
        .pastLock, .above, wayOut: .back, title: past,
        main: PageButton("tomorrow", tomorrow, .main))
    }
    return Page(
      .pastLock, .above, wayOut: .back, title: words.nowOrTomorrow, lead: past,
      main: PageButton("lock-now", words.lockNow(until: now.clock(on.unlock)), .main),
      others: [PageButton("tomorrow", tomorrow, .outline)])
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
