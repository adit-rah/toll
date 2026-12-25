import Foundation
import Promises
import Words

extension Setup {
  static var whichApps: Page {
    Page(
      .whichApps, .above, wayOut: .back, step: step(5), title: words.whichApps,
      lead: words.leaveOut, main: PageButton("choose", shared.continueOn, .main))
  }

  static var noAccess: Page {
    Page(
      .noAccess, .above, wayOut: .back, step: step(5), title: words.cantLockYet,
      lead: words.turnOnScreenTime, main: PageButton("choose", words.turnOnAccess, .main),
      others: [PageButton("no-lock", words.withoutLocking)])
  }

  /// Whether anything would lock tonight.
  static func canLock(_ now: Snapshot) -> Bool {
    switch now.lock.state {
    case .notSetUp(.access), .notSetUp(.apps), .broken: false
    default: now.lock.apps > 0
    }
  }

  static func firstPlan(_ state: State, _ now: Snapshot) -> Page {
    guard let plan = now.plan, let times = LockTimes(now) else {
      return state.choosesLock
        ? Page(
          .firstPlan, .list, wayOut: .back, step: step(6), title: words.whenToLock,
          main: PageButton("times", shared.continueOn, .main))
        : nothingFound(.firstPlan, step: 6)
    }
    let around = around(plan, state, times)
    let list: [Part] = around.isEmpty ? [] : [.heading(words.aroundIt), .rows(around)]
    if !canLock(now) {
      return Page(
        .firstPlan, .list, wayOut: .back, step: step(6), title: words.yourPlan,
        lead: words.changeLater,
        parts: [
          .card(Card(title: words.nothingLocks, detail: words.noApps)),
          .button(PageButton("choose", shared.chooseApps, .outline)),
        ] + list, main: PageButton("start", words.startWithoutLocking, .main))
    }
    return Page(
      .firstPlan, .list, wayOut: .back, step: step(6), title: words.yourPlan,
      parts: whenItLocks(times, now) + list,
      main: PageButton("start", words.startTonight, .main),
      others: [PageButton("how-sleep-works", shared.howSleepWorks)])
  }

  private static func whenItLocks(_ times: LockTimes, _ now: Snapshot) -> [Part] {
    let apps = shared.appsLock(now.lock.apps)
    if let each = times.byDay {
      let rows = evenings(now).map { day in
        Row("night-\(day)", words.evening(day), end: .nothing(each.byWeekday[day].map(words.range)))
      }
      let card = Card(title: apps, detail: words.canStillUnlock, locked: true, opens: "times")
      return [.card(card), .rows(rows)]
    }
    let card = Card(
      label: apps, title: words.range(times.week), detail: words.canStillUnlock, locked: true,
      opens: "times")
    guard let weekend = times.weekend else { return [.card(card)] }
    return [
      .card(card), .card(Card(label: words.weekend, title: words.range(weekend), locked: true)),
    ]
  }

  /// Every line but the lock, from waking, each with its switch. One that's off stays where it was.
  private static func around(_ plan: Plan, _ state: State, _ times: LockTimes) -> [Row] {
    let own: (PlanLineKind) -> Bool = { $0 != .lock && $0 != .unlock }
    let off = Set(state.off.map(\.kind))
    let gone = plan.leftOut.filter { $0.why == .theyRemovedIt && !off.contains($0.kind) }
      .map { PlanLine($0.kind, at: nil, reason: .theyChose) }
    let on = plan.lines.filter { own($0.kind) && !off.contains($0.kind) }
    func place(_ line: PlanLine) -> Int {
      line.time.map { ($0.minutes - times.week.unlock.minutes + 1440) % 1440 } ?? 0
    }
    let all = (on.map { ($0, true) } + (state.off + gone).map { ($0, false) })
      .filter { own($0.0.kind) }
      .sorted { (place($0.0), $0.0.kind.rawValue) < (place($1.0), $1.0.kind.rawValue) }
    return all.map { line, isOn in
      Row(
        // Each night has its own, and this is one of them.
        line.kind.rawValue,
        time: times.byDay == nil ? line.time.map { Phrase(Format.time($0)) } : nil,
        words.name(of: line.kind), detail: words.why(line), end: .toggle(isOn))
    }
  }

  static func pastLock(_ now: Snapshot) -> Page {
    guard let times = LockTimes(now) else { return nothingFound(.pastLock, step: 6) }
    guard let on = times.on(now), let next = times.next(now) else {
      return Page(
        .pastLock, .above, wayOut: .back, title: words.yourPlan,
        main: PageButton("start", words.startTonight, .main))
    }
    let tomorrow = words.start(startMoment(next.lock, now))
    let past = words.pastLock(now.clock(on.lock))
    guard mayLockNow(on, now) else {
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
  private static func startMoment(_ lock: Date, _ now: Snapshot) -> String {
    let time = now.clock(lock)
    let isMidnight = time == TimeOfDay(0)
    let day = Format.day(
      isMidnight ? lock.addingTimeInterval(-3600) : lock, now: now.now, in: now.calendar)
    return day == "today" ? Format.time(time) : "\(day) at \(Format.time(time))"
  }

  static func mayLockNow(_ on: Span, _ now: Snapshot) -> Bool {
    on.unlock.timeIntervalSince(now.now) >= Double(Numbers.lockNowNeeds * 60)
  }
}
