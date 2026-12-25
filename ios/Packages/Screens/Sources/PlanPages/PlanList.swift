import Foundation
import Promises
import Words

/// "Your plan": each line with its time, then what was left out.
enum PlanList {
  static func page(_ state: YourPlan.State, _ now: Snapshot, _ words: PlanPageWords) -> Page {
    guard let plan = now.plan else {
      return Page(
        .yourPlan, .list, wayOut: .back, title: words.shared.yourPlan, lead: words.noPlanYet,
        main: now.lock.isNight ? nil : PageButton("setup", words.shared.getStarted, .main))
    }
    let night = now.lock.isNight
    var rows: [Row] = []
    for line in plan.lines {
      // The alarm that rings as the apps unlock is part of waking up.
      if line.kind == .alarm, line.time == plan.line(.unlock)?.time { continue }
      if let row = row(line, plan, now, words) { rows.append(row) }
      if line.kind == .lock, let bed = bed(plan, now, words) { rows.append(bed) }
    }
    var parts: [Part] = state.undoPart(now, words) + [.rows(rows)]
    var others: [PageButton] = []
    if !night {
      let out = leftOut(plan, now, words)
      if !out.isEmpty { parts += [.heading(words.notInYourPlan), .rows(out)] }
      parts.append(.rows([Row("how-sleep-works", words.shared.howSleepWorks)]))
      others = [PageButton("not-working", words.somethingIsntWorking, .outline)]
    }
    let next = night ? nil : next(now, words)
    // Under the picture, not over it: a long list can't be read on the sky.
    return Page(
      .yourPlan, .above, wayOut: .back, title: words.shared.yourPlan, lead: next?.said,
      parts: parts, others: others,
      picture: next.map { .window(now.window, at: $0.time) })
  }

  private static func next(_ now: Snapshot, _ words: PlanPageWords)
    -> (said: Phrase, time: TimeOfDay)?
  {
    guard let moment = now.tonight?.next(after: now.now) else { return nil }
    let time = now.timeOfDay(moment.at)
    return (words.next(moment.line.kind, Format.time(time)), time)
  }

  private static func row(
    _ line: PlanLine, _ plan: Plan, _ now: Snapshot, _ words: PlanPageWords
  ) -> Row? {
    if let time = line.time, !now.maySay(time) { return nil }
    if line.time == nil, now.lock.isNight { return nil }
    var time = line.time.map { Phrase(Format.time($0)) }
    if line.kind == .goOutside, line.time == nil { time = nil }
    return Row(
      line.kind.rawValue, time: time, now.name(of: line.kind, words),
      detail: detail(line, plan, now, words),
      end: now.lock.isNight ? .nothing(nil) : .opens(nil), strong: line.kind == .lock)
  }

  private static func detail(
    _ line: PlanLine, _ plan: Plan, _ now: Snapshot, _ words: PlanPageWords
  ) -> Phrase? {
    switch line.kind {
    case .unlock: wakeDetail(plan, now, words)
    case .goOutside: line.time == nil ? words.onceItsLight : words.onYourHomeScreen
    case .lastCoffee: words.onYourHomeScreen
    case .freeTime: line.ends.flatMap { now.maySay($0) ? words.until(Format.time($0)) : nil }
    case .lock: words.lockDetail(now.lock)
    case .alarm, .dimLights, .tomorrowsTasks, .reminder: words.reason(line)
    }
  }

  /// "Alarm on" only once iPhone has said it may ring.
  private static func wakeDetail(_ plan: Plan, _ now: Snapshot, _ words: PlanPageWords)
    -> Phrase?
  {
    var said: [String] = []
    if let alarm = plan.line(.alarm), alarm.time == plan.line(.unlock)?.time {
      switch now.allowed[.alarms] {
      case true?: said.append(words.alarmOn.text)
      case false?:
        if let time = alarm.time, now.maySay(time) {
          said.append(words.setYourOwnAlarm(Format.time(time)).text)
        }
      case nil: break
      }
    }
    if let weekend = now.weekendTime(of: .unlock), now.maySay(weekend) {
      said.append(words.onWeekends(Format.time(weekend)).text)
    }
    return said.isEmpty ? nil : Phrase(said.joined(separator: ". "))
  }

  /// When they usually fall asleep, only from nights iPhone measured.
  private static func bed(_ plan: Plan, _ now: Snapshot, _ words: PlanPageWords) -> Row? {
    guard case .sleep = plan.from, !now.lock.isNight,
      let asleep = now.facts.value(.asleep, at: now.now)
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
