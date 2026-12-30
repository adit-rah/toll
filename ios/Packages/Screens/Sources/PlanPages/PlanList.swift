import Foundation
import Pages
import Promises
import Words

/// "Your plan": each line with its time, then what was left out.
enum PlanList {
  static func page(_ state: YourPlan.State, _ now: Snapshot, _ words: PlanPageWords) -> Page {
    guard let plan = now.plan else { return noPlan(now, words) }
    let night = now.lock.isNight
    var rows: [Row] = []
    if night, let row = appsUnlock(now, words) { rows.append(row) }
    for line in plan.lines {
      // Once the lock time has come, the lock is no longer ahead. What's ahead is the unlock.
      if night, line.kind == .lock { continue }
      // The alarm that rings as the apps unlock is part of waking up.
      if line.kind == .alarm, now.shown(line).time == now.line(.unlock)?.time { continue }
      if let row = row(now.shown(line), plan, now, words) {
        // With nothing of its own to say, waking up is the row above it.
        if night, line.kind == .unlock, row.detail == nil,
          rows.contains(where: { $0.id == "apps-unlock" && $0.time == row.time })
        {
          continue
        }
        rows.append(row)
      }
      if line.kind == .lock, let bed = bed(plan, now, words) { rows.append(bed) }
    }
    var parts: [Part] = state.undoPart(now, words) + [.rows(rows)]
    if !night {
      let out = leftOut(plan, now, words)
      if !out.isEmpty { parts += [.heading(words.notInYourPlan), .rows(out)] }
      parts.append(.rows([Row("how-sleep-works", words.shared.howSleepWorks)]))
      // Last in the list, so it never stands over a line of the plan.
      parts.append(.button(PageButton("not-working", words.somethingIsntWorking, .outline)))
    }
    let next = night ? nil : next(now, words)
    // The title and its line stand on the sky, and the list hangs from the bottom.
    return Page(
      .yourPlan, .home, wayOut: .back, title: words.shared.yourPlan, lead: next?.said,
      parts: parts,
      picture: next.map { .window(now.window, at: $0.time) })
  }

  /// Setting up is only for someone who has no plan, never for one that can't be read.
  private static func noPlan(_ now: Snapshot, _ words: PlanPageWords) -> Page {
    let title = words.shared.yourPlan
    switch now.planState {
    case .notMade, .here:
      return Page(
        .yourPlan, .list, wayOut: .back, title: title, lead: words.noPlanYet,
        main: now.lock.isNight ? nil : PageButton("setup", words.shared.getStarted, .main))
    case .reading:
      return Page(.yourPlan, .list, wayOut: .back, title: title)
    case .unreadable:
      var parts: [Part] = []
      if case .locks(let span?) = now.lock.outlook {
        parts.append(.words(words.shared.appsStillLock(at: now.timeOfDay(span.lock))))
      }
      return Page(
        .yourPlan, .list, wayOut: .back, title: title, lead: words.shared.planCantBeRead,
        parts: parts,
        main: PageButton("try-again", words.shared.tryAgain, .main))
    }
  }

  private static func appsUnlock(_ now: Snapshot, _ words: PlanPageWords) -> Row? {
    let span: Span? =
      switch now.lock.outlook {
      case .locked(let span), .unlocked(_, let span): span
      case .locks, .due, .overdue, .wontLock: nil
      }
    guard let span else { return nil }
    return Row(
      "apps-unlock", time: Phrase(Format.time(now.timeOfDay(span.unlock))), words.appsUnlock,
      end: .nothing(nil), strong: true)
  }

  private static func next(_ now: Snapshot, _ words: PlanPageWords)
    -> (said: Phrase, time: TimeOfDay)?
  {
    let comes = now.lock.outlook.willLock
    let ahead = now.tonight?.lines.first { $0.at > now.now && (comes || $0.line.kind != .lock) }
    guard let moment = ahead else { return nil }
    let time = now.timeOfDay(moment.at)
    let curtains = now.facts.value(.opensCurtains, at: now.now) == true
    return (words.next(moment.line.kind, Format.time(time), curtains: curtains), time)
  }

  private static func row(
    _ line: PlanLine, _ plan: Plan, _ now: Snapshot, _ words: PlanPageWords
  ) -> Row? {
    if let time = line.time, !now.maySay(time) { return nil }
    if line.time == nil, now.lock.isNight { return nil }
    // No time is put to a lock that isn't coming.
    let held = line.kind == .lock && !now.lock.outlook.keepsItsTime
    let time = held ? nil : line.time.map { Phrase(Format.time($0)) }
    return Row(
      line.kind.rawValue, time: time, now.name(of: line.kind, words),
      detail: now.isPassedByLock(line)
        ? words.chooseBeforeTheLock : detail(line, plan, now, words),
      end: now.lock.isNight ? .nothing(nil) : .opens(nil), strong: line.kind == .lock,
      locked: line.kind == .lock && !held)
  }

  private static func detail(
    _ line: PlanLine, _ plan: Plan, _ now: Snapshot, _ words: PlanPageWords
  ) -> Phrase? {
    switch line.kind {
    case .unlock: wakeDetail(plan, now, words)
    case .goOutside: line.time == nil ? words.onceItsLight : words.onYourHomeScreen
    case .lastCoffee: words.onYourHomeScreen
    case .freeTime: line.ends.flatMap { now.maySay($0) ? words.until(Format.time($0)) : nil }
    case .lock: now.lockDetail(words)
    case .alarm: words.reason(line)
    // Their reasons count from the lock, which may not be coming.
    case .dimLights, .tomorrowsTasks, .reminder:
      now.lock.outlook.willLock ? words.reason(line) : nil
    }
  }

  /// "Alarm on" only once iPhone has said it may ring.
  private static func wakeDetail(_ plan: Plan, _ now: Snapshot, _ words: PlanPageWords)
    -> Phrase?
  {
    var said: [String] = []
    if let alarm = now.line(.alarm), alarm.time == now.line(.unlock)?.time {
      switch now.allowed[.alarms] {
      case true?: said.append(words.alarmOn.text)
      case false?:
        if let time = alarm.time, now.maySay(time) {
          said.append(words.setYourOwnAlarm(Format.time(time)).text)
        }
      case nil: break
      }
    }
    if let weekend = now.weekendTime(of: .unlock), now.maySay(weekend),
      weekend != now.line(.unlock)?.time
    {
      said.append(words.onWeekends(Format.time(weekend)).text)
    }
    return said.isEmpty ? nil : Phrase(said.joined(separator: ". "))
  }

  /// When they usually fall asleep, only from nights iPhone measured.
  private static func bed(_ plan: Plan, _ now: Snapshot, _ words: PlanPageWords) -> Row? {
    guard case .sleep = plan.from, !now.lock.isNight,
      let asleep = now.asleepTime
    else { return nil }
    return Row("bed", time: Phrase(Format.time(asleep)), words.bedWhenSleepy, detail: words.often)
  }

  /// A line is offered back only where adding it would put it in.
  private static func leftOut(_ plan: Plan, _ now: Snapshot, _ words: PlanPageWords) -> [Row] {
    plan.leftOut.compactMap { out in
      switch out.why {
      case .justTheLock, .situation: nil
      case .theyRemovedIt, .notAsked, .answerRuledItOut, .shortOfSleep:
        Row(
          "add-\(out.kind.rawValue)", now.name(of: out.kind, words), detail: words.why(out.why),
          end: .button(words.add))
      }
    }
  }
}
