import Foundation
import Pages
import PlanEngine
import Promises
import Words

/// One line's page: its time, why, what was used, and what can be done with it.
enum Why {
  static func page(
    _ kind: PlanLineKind, _ state: YourPlan.State, _ now: Snapshot, _ words: PlanPageWords
  ) -> Page {
    let id = PageID.why(kind)
    guard let line = now.plan?.line(kind) else {
      // Not read is not left out.
      if now.planState == .reading || now.planState == .unreadable {
        let lead: Phrase? = now.planState == .unreadable ? words.shared.planCantBeRead : nil
        return Page(
          .why(kind), .list, wayOut: .back, title: now.name(of: kind, words), lead: lead)
      }
      return leftOut(kind, state, now, words)
    }
    let night = now.lock.isNight
    let shown = now.shown(line)
    let time = shown.time
    let title: Phrase =
      if night {
        kind == .lock && now.lock.isLocked ? words.appsUnlock : now.name(of: kind, words)
      } else if kind == .lock, !now.lock.outlook.keepsItsTime {
        now.name(of: kind, words)
      } else if let time {
        words.why(Format.time(time))
      } else if kind == .goOutside, now.facts.value(.opensCurtains, at: now.now) == true {
        words.openTheCurtains
      } else {
        words.goOutsideOnceLight
      }
    // Under "Apps unlock", only the unlock's own reason belongs.
    let unlocking = kind == .lock && now.lock.isLocked
    let said = words.reason(shown)
    let health = words.health(kind)
    var parts: [Part] = state.undoPart(now, words)
    if kind == .lock, !now.lock.outlook.willLock {
      parts.append(.words(now.lockDetail(words)))
    }
    let passed = !night && now.isPassedByLock(line)
    if let refused = refusal(state, kind, line, now, words) {
      parts.append(.words(refused))
    } else if passed {
      parts.append(.words(words.chooseBeforeTheLock))
    }
    // Coffee's sentence and what was used already say why, unless they or tonight changed it.
    let needsReason = kind != .lastCoffee || line.byHand || shown.reason == .tonightOnly
    if health != nil, needsReason { parts.append(.words(said)) }
    if !night {
      // The evening lines move with the lock, so only the night's own times are said twice.
      if [.lock, .unlock, .alarm].contains(kind), let weekend = now.weekendTime(of: kind) {
        parts.append(.note(words.fridayAndSaturday(Format.time(weekend))))
      }
      if kind == .unlock, now.plan?.line(.alarm) != nil {
        parts.append(.rows([Row("alarm", words.alarm)]))
      }
      let used = used(shown, now, words)
      if !used.isEmpty { parts += [.heading(words.whatWasUsed), .rows(used)] }
      var about: [Row] = []
      if kind == .lastCoffee, !line.byHand {
        about.append(Row("sure", words.howSure, end: .nothing(words.fair)))
      } else if shown.isGeneralRule {
        parts.append(.note(words.generalRule))
      }
      if health != nil { about.append(Row("sources", words.whereFrom)) }
      if !about.isEmpty { parts.append(.rows(about)) }
    }
    // Blocks, each of which does something. White is for what can only be done now.
    var others: [PageButton] = []
    if !night {
      if kind.canBeTakenOut { others.append(PageButton("take-out", words.takeOut, .quiet)) }
      others.append(PageButton("change", words.change, .quiet))
    }
    var main =
      passed ? line.time.map { PageButton("keep", words.keep(Format.time($0)), .main) } : nil
    if kind == .goOutside, !night, now.asksIfOutside {
      main = PageButton("outside", words.shared.imOutside, .main)
    }
    return Page(
      id, .list, wayOut: .back, title: title,
      lead: unlocking ? now.plan?.line(.unlock).map(words.reason) : health ?? said, parts: parts,
      main: main, others: others)
  }

  /// The shape of a line's "What was used", for a card with no line of its own.
  static func usedPage(_ id: PageID, _ now: Snapshot, _ words: PlanPageWords) -> Page {
    // At night no page says any time but the lock's and the wake-up, as on a line's page.
    var rows: [Row] = []
    if !now.lock.isNight {
      if id == .usedCoffee { rows.append(coffeeRow(words)) }
      if let plan = now.plan, let time = now.asleepTime {
        rows.append(asleepRow(time, plan, words))
      }
    }
    return Page(
      id, .list, wayOut: .close, title: words.whatWasUsed,
      lead: now.plan == nil ? words.noPlanYet : nil, parts: rows.isEmpty ? [] : [.rows(rows)])
  }

  private static func coffeeRow(_ words: PlanPageWords) -> Row {
    Row(
      "coffee", words.coffeeAfterLunch, detail: words.shared.youToldTheApp,
      end: .nothing(words.mostDays))
  }

  private static func asleepRow(_ time: TimeOfDay, _ plan: Plan, _ words: PlanPageWords) -> Row {
    Row(
      "asleep", words.whenYouFallAsleep, detail: words.source(plan.from),
      end: .nothing(Phrase(Format.time(time))))
  }

  private static func refusal(
    _ state: YourPlan.State, _ kind: PlanLineKind, _ line: PlanLine, _ now: Snapshot,
    _ words: PlanPageWords
  ) -> Phrase? {
    guard let asked = state.asked, asked.kind == kind, asked.time != line.time,
      now.now.timeIntervalSince(asked.at) < Numbers.refusalSeconds
    else { return nil }
    return words.chooseBeforeTheLock
  }

  /// By day this is never a dead end: it says how to get the line, or why it can't be had.
  private static func leftOut(
    _ kind: PlanLineKind, _ state: YourPlan.State, _ now: Snapshot, _ words: PlanPageWords
  ) -> Page {
    let why = now.plan?.leftOut.first { $0.kind == kind }?.why
    let said: Phrase
    var main: PageButton?
    if now.plan == nil {
      said = words.noPlanYet
      main = PageButton("setup", words.shared.getStarted, .main)
    } else if kind == .alarm, now.allowed[.alarms] == false {
      let wake = now.plan?.line(.unlock)?.time.flatMap { now.maySay($0) ? $0 : nil }
      said = words.setYourOwnAlarmInstead(wake.map { Format.time($0) })
    } else {
      said = why.map(words.why) ?? words.notInYourPlan
      if why != .justTheLock, why != .situation {
        main = PageButton("add", words.addIt, .main)
      }
    }
    return Page(
      .why(kind), .list, wayOut: .back, title: now.name(of: kind, words), lead: said,
      parts: state.undoPart(now, words), main: now.lock.isNight ? nil : main)
  }

  /// "What was used": only what really went into this time.
  private static func used(_ line: PlanLine, _ now: Snapshot, _ words: PlanPageWords) -> [Row] {
    guard let plan = now.plan, !line.byHand, line.reason != .tonightOnly else { return [] }
    switch line.kind {
    case .lock: return asleep(plan, now, words).map { [$0] } ?? []
    case .unlock: return awake(line, plan, now, words).map { [$0] } ?? []
    case .alarm: return []
    case .goOutside:
      return now.line(.unlock).flatMap { fact($0, now.name(of: .unlock, words), words) }.map {
        [$0]
      } ?? []
    case .lastCoffee:
      guard case .beforeLock = line.reason else { return lockRow(plan, now, words) }
      return (asleep(plan, now, words).map { [$0] } ?? lockRow(plan, now, words)) + [
        coffeeRow(words)
      ]
    case .freeTime, .dimLights, .tomorrowsTasks, .reminder:
      return lockRow(plan, now, words)
    }
  }

  private static func fact(_ line: PlanLine, _ name: Phrase, _ words: PlanPageWords) -> Row? {
    line.time.map {
      Row(
        "used-\(line.kind.rawValue)", name, detail: words.reason(line),
        end: .nothing(Phrase(Format.time($0))))
    }
  }

  private static func lockRow(_ plan: Plan, _ now: Snapshot, _ words: PlanPageWords) -> [Row] {
    guard now.lock.outlook.willLock else { return [] }
    return now.line(.lock).flatMap { fact($0, words.appsLock, words) }.map { [$0] } ?? []
  }

  /// Said only when the lock's own time was made from it.
  private static func asleep(_ plan: Plan, _ now: Snapshot, _ words: PlanPageWords) -> Row? {
    guard let reason = plan.line(.lock)?.reason, reason.isFromSleepTimes,
      let time = now.asleepTime
    else { return nil }
    return asleepRow(time, plan, words)
  }

  private static func awake(
    _ line: PlanLine, _ plan: Plan, _ now: Snapshot, _ words: PlanPageWords
  ) -> Row? {
    guard line.reason == .usualWaking || line.reason == .timeTheyGave,
      let time = now.facts.value(.awake, at: now.now)
    else { return nil }
    return Row(
      "awake", words.whenYouWake, detail: words.source(plan.from),
      end: .nothing(Phrase(Format.time(time))))
  }
}

extension PlanReason {
  var isFromSleepTimes: Bool {
    switch self {
    case .beforeSleep, .timeTheyGave, .fromSteps: true
    default: false
    }
  }
}

extension PlanLine {
  /// A gap the app chose, the same for everyone who has the line.
  var isGeneralRule: Bool {
    switch reason {
    case .beforeLock, .afterWaking: !byHand
    default: false
    }
  }
}
